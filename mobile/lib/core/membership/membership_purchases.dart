import 'dart:async';

import 'package:flutter/foundation.dart';

import '../api/posego_api_client.dart';
import '../auth/auth_session.dart';
import 'membership_api.dart';
import 'membership_gate.dart';
import 'store_client.dart';

enum PurchasePhase {
  idle,
  purchasing,
  verifying,
  pending,
  success,
  failed,
  cancelled,
}

/// 購買失敗的原因，畫面依它顯示提示。
enum PurchaseFailure {
  /// 此訂閱已綁定其他帳號（409）。
  ownedByOtherAccount,

  /// 伺服器拒絕這筆收據（422 等永久性錯誤）。
  rejected,

  /// 暫時無法確認（網路、伺服器 5xx、登入過期）；交易沒有結案，稍後商店會重送。
  cannotConfirm,

  /// 商店回報錯誤。
  storeError,
}

class PurchaseState {
  const PurchaseState(this.phase, [this.failure]);

  static const idle = PurchaseState(PurchasePhase.idle);

  final PurchasePhase phase;
  final PurchaseFailure? failure;

  bool get inProgress =>
      phase == PurchasePhase.purchasing || phase == PurchasePhase.verifying;

  @override
  bool operator ==(Object other) =>
      other is PurchaseState &&
      other.phase == phase &&
      other.failure == failure;

  @override
  int get hashCode => Object.hash(phase, failure);
}

/// 購買流程：把商店的交易送到伺服器驗證，成功後更新 [MembershipGate]，再通知商店結案。
///
/// 收據視同憑證，只在記憶體裡傳遞，不存、不寫 log。
class MembershipPurchases {
  MembershipPurchases({
    required this.store,
    required this.api,
    required this.gate,
    required this.auth,
    String? platform,
  }) : platform =
           platform ??
           (defaultTargetPlatform == TargetPlatform.iOS ? 'apple' : 'google');

  final StoreClient store;
  final MembershipApi? api;
  final MembershipGate gate;
  final AuthSession auth;

  /// `apple` 或 `google`。
  final String platform;

  final _state = ValueNotifier<PurchaseState>(PurchaseState.idle);
  StreamSubscription<List<StorePurchase>>? _subscription;
  final _inFlight = <Future<void>>{};

  /// 還沒登入時收到的交易：不驗證、不結案，登入後再處理。
  final _deferred = <StorePurchase>[];

  ValueListenable<PurchaseState> get state => _state;

  void start() {
    if (_subscription != null) return;
    _subscription = store.purchaseStream.listen(_onPurchases);
    auth.addListener(_onAuthChanged);
  }

  Future<void> dispose() async {
    auth.removeListener(_onAuthChanged);
    await _subscription?.cancel();
    _subscription = null;
    _state.dispose();
  }

  /// 把狀態還原成閒置（畫面顯示完提示後呼叫）。
  void reset() {
    if (_state.value != PurchaseState.idle) _state.value = PurchaseState.idle;
  }

  /// 開始購買；結果由 [state] 回報。
  Future<void> buy(StoreProduct product) async {
    _state.value = const PurchaseState(PurchasePhase.purchasing);
    try {
      await store.buy(product);
    } on Object catch (e) {
      debugPrint('開始購買失敗：${e.runtimeType}');
      _state.value = const PurchaseState(
        PurchasePhase.failed,
        PurchaseFailure.storeError,
      );
    }
  }

  /// 恢復購買：請商店重送交易、等這些交易驗證完，再向伺服器更新一次會員狀態。
  Future<void> restore() async {
    try {
      await store.restore();
    } on Object catch (e) {
      debugPrint('恢復購買失敗：${e.runtimeType}');
    }
    // 讓商店重送的交易先進到 stream，再等它們處理完。
    await Future<void>.delayed(Duration.zero);
    await Future.wait(_inFlight.toList());
    await gate.refresh();
  }

  void _onAuthChanged() {
    if (!auth.isSignedIn || _deferred.isEmpty) return;
    final pending = List.of(_deferred);
    _deferred.clear();
    _onPurchases(pending);
  }

  void _onPurchases(List<StorePurchase> purchases) {
    for (final purchase in purchases) {
      late final Future<void> task;
      task = _handle(purchase).whenComplete(() => _inFlight.remove(task));
      _inFlight.add(task);
    }
  }

  Future<void> _handle(StorePurchase purchase) async {
    switch (purchase.status) {
      case StorePurchaseStatus.pending:
        _state.value = const PurchaseState(PurchasePhase.pending);
      case StorePurchaseStatus.purchased || StorePurchaseStatus.restored:
        await _verify(purchase);
      case StorePurchaseStatus.canceled:
        await _completeIfNeeded(purchase);
        _state.value = const PurchaseState(PurchasePhase.cancelled);
      case StorePurchaseStatus.error:
        await _completeIfNeeded(purchase);
        _state.value = const PurchaseState(
          PurchasePhase.failed,
          PurchaseFailure.storeError,
        );
    }
  }

  Future<void> _verify(StorePurchase purchase) async {
    final api = this.api;
    if (api == null || !auth.isSignedIn) {
      // 不驗證也不結案，留給登入後（或下次啟動時商店重送）處理。
      _deferred.add(purchase);
      return;
    }
    _state.value = const PurchaseState(PurchasePhase.verifying);
    try {
      final status = await api.verifySubscription(
        platform: platform,
        productId: purchase.productId,
        receipt: purchase.verificationData,
      );
      gate.applyServerStatus(status);
      await _completeIfNeeded(purchase);
      _state.value = status.active
          ? const PurchaseState(PurchasePhase.success)
          : PurchaseState.idle;
    } on ApiException catch (e) {
      if (e.statusCode == 409) {
        await _completeIfNeeded(purchase);
        _state.value = const PurchaseState(
          PurchasePhase.failed,
          PurchaseFailure.ownedByOtherAccount,
        );
      } else if (e.isPermanentRejection) {
        // 重送也不會成功：結案，否則商店會一直重送。
        await _completeIfNeeded(purchase);
        _state.value = const PurchaseState(
          PurchasePhase.failed,
          PurchaseFailure.rejected,
        );
      } else {
        _cannotConfirm();
      }
    } on Object catch (e) {
      debugPrint('驗證購買失敗：${e.runtimeType}');
      _cannotConfirm();
    }
  }

  /// 暫時無法確認：不結案，之後商店會重送（Android 要在 3 天內結案）。
  void _cannotConfirm() => _state.value = const PurchaseState(
    PurchasePhase.failed,
    PurchaseFailure.cannotConfirm,
  );

  Future<void> _completeIfNeeded(StorePurchase purchase) async {
    if (!purchase.pendingComplete) return;
    try {
      await store.complete(purchase);
    } on Object catch (e) {
      debugPrint('結案失敗：${e.runtimeType}');
    }
  }
}
