import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/about/about_info.dart';
import 'package:posego/core/api/posego_api_client.dart';
import 'package:posego/core/auth/auth_session.dart';
import 'package:posego/core/di/app_services.dart';
import 'package:posego/core/membership/membership_config.dart';
import 'package:posego/core/membership/membership_gate.dart';
import 'package:posego/core/membership/membership_purchases.dart';
import 'package:posego/core/membership/membership_status.dart';
import 'package:posego/core/membership/store_client.dart';
import 'package:posego/features/membership/membership_screen.dart';

import 'helpers/fake_store_client.dart';
import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

void main() {
  late GoRouter router;
  late StubStoreClient store;
  late FakeMembershipApi api;
  late InMemoryAuthSession auth;
  late MembershipGate gate;
  late MembershipPurchases purchases;
  late List<Uri> opened;

  /// 在 testWidgets 的 FakeAsync 區域內建立：stream 與 microtask 才會跟著 pump 前進
  /// （放在 setUp 會落在真實的 event loop，pump 推不動）。
  void initEnv() {
    router = createAppRouter();
    store = StubStoreClient();
    api = FakeMembershipApi(status: activeYearly());
    auth = InMemoryAuthSession(token: 'token');
    gate = freeMembershipGate(api: api, auth: auth);
    purchases = MembershipPurchases(
      store: store,
      api: api,
      gate: gate,
      auth: auth,
      platform: 'apple',
    )..start();
    opened = [];
    addTearDown(() async {
      router.dispose();
      await purchases.dispose();
      await store.close();
    });
  }

  void testScreen(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(name, (tester) async {
        initEnv();
        await body(tester);
      });

  AppServices services() => fakeServices(
    auth: auth,
    membership: gate,
    store: store,
    purchases: purchases,
    openUrl: (url) async {
      opened.add(url);
      return true;
    },
  );

  Future<void> pumpScreen(WidgetTester tester, {bool settle = true}) async {
    useZhTwPhone(tester);
    await tester.pumpWidget(PoseGoApp(services: services(), router: router));
    await tester.pumpAndSettle();
    unawaited(router.push(Routes.membership));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  Finder text(String s) => find.text(s);

  Future<void> agree(WidgetTester tester) async {
    await tester.tap(find.byKey(MembershipKeys.agree));
    await tester.pump();
  }

  bool primaryEnabled(WidgetTester tester) =>
      tester
          .widget<FilledButton>(find.byKey(MembershipKeys.primary))
          .onPressed !=
      null;

  testScreen('方案卡顯示商店價格與「其後 …／年」，年訂閱預設選取', (tester) async {
    await pumpScreen(tester);

    expect(find.byKey(ScreenKeys.membership), findsOneWidget);
    expect(find.byKey(MembershipKeys.carousel), findsOneWidget);
    expect(text('全部 400 式與構圖輔助'), findsOneWidget);
    expect(text('7 天免費試用'), findsOneWidget);
    expect(text('其後 NT\$990／年'), findsOneWidget);
    expect(text('NT\$150／月'), findsOneWidget);
    expect(text('立即開啟 7 天試用'), findsOneWidget);
    // 年訂閱排在第一張。
    final yearly = tester.getTopLeft(
      find.byKey(MembershipKeys.planCard(MembershipPlan.yearly)),
    );
    final monthly = tester.getTopLeft(
      find.byKey(MembershipKeys.planCard(MembershipPlan.monthly)),
    );
    expect(yearly.dx, lessThan(monthly.dx));
  });

  testScreen('價格字級不小於試用字樣（Apple 3.1.2）', (tester) async {
    await pumpScreen(tester);
    double size(Key key) =>
        tester.widget<Text>(find.byKey(key)).style!.fontSize!;
    expect(
      size(MembershipKeys.planPrice(MembershipPlan.yearly)),
      greaterThanOrEqualTo(size(MembershipKeys.planTrial)),
    );
  });

  testScreen('沒有試用資格：不顯示試用字樣，按鈕改成「訂閱年方案」', (tester) async {
    store.catalog = StubStoreClient.defaultCatalog(introEligible: false);
    await pumpScreen(tester);
    expect(find.byKey(MembershipKeys.planTrial), findsNothing);
    expect(text('NT\$990／年'), findsOneWidget);
    expect(text('訂閱年方案'), findsOneWidget);
  });

  testScreen('載入中顯示骨架，載入完成換成方案卡', (tester) async {
    final completer = Completer<List<StoreProduct>>();
    store.productsCompleter = completer;
    await pumpScreen(tester, settle: false);
    await tester.pump();

    expect(find.byKey(MembershipKeys.planSkeleton), findsOneWidget);
    expect(
      find.byKey(MembershipKeys.planCard(MembershipPlan.yearly)),
      findsNothing,
    );

    completer.complete(store.catalog);
    await tester.pumpAndSettle();
    expect(find.byKey(MembershipKeys.planSkeleton), findsNothing);
    expect(
      find.byKey(MembershipKeys.planCard(MembershipPlan.yearly)),
      findsOneWidget,
    );
  });

  testScreen('取不到方案：顯示「暫時無法取得方案」，重新載入後恢復', (tester) async {
    store.productsError = StateError('離線');
    await pumpScreen(tester);
    expect(find.byKey(MembershipKeys.plansError), findsOneWidget);
    expect(text('暫時無法取得方案'), findsOneWidget);

    store.productsError = null;
    await tester.tap(find.byKey(MembershipKeys.plansRetry));
    await tester.pumpAndSettle();
    expect(find.byKey(MembershipKeys.plansError), findsNothing);
    expect(text('其後 NT\$990／年'), findsOneWidget);
  });

  testScreen('八項權益都列出來', (tester) async {
    await pumpScreen(tester);
    for (final feature in MembershipFeature.values) {
      await tester.scrollUntilVisible(
        find.byKey(MembershipKeys.benefit(feature)),
        80,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(MembershipKeys.benefit(feature)), findsOneWidget);
    }
    expect(text('免費每場景 1 人前 8 式、2 人前 2 式'), findsOneWidget);
    expect(text('免費只有三分法'), findsOneWidget);
  });

  testScreen('沒勾同意時主要按鈕停用，勾了才能按', (tester) async {
    await pumpScreen(tester);
    expect(primaryEnabled(tester), isFalse);
    await agree(tester);
    expect(primaryEnabled(tester), isTrue);
    await agree(tester);
    expect(primaryEnabled(tester), isFalse);
  });

  testScreen('按鈕文字隨方案切換', (tester) async {
    await pumpScreen(tester);
    expect(text('立即開啟 7 天試用'), findsOneWidget);
    await tester.tap(
      find.byKey(MembershipKeys.planCard(MembershipPlan.monthly)),
    );
    await tester.pump();
    expect(text('訂閱月方案'), findsOneWidget);
    await tester.tap(
      find.byKey(MembershipKeys.planCard(MembershipPlan.yearly)),
    );
    await tester.pump();
    expect(text('立即開啟 7 天試用'), findsOneWidget);
  });

  testScreen('未登入按購買：導到登入畫面，不呼叫商店', (tester) async {
    auth.signOut();
    await pumpScreen(tester);
    await agree(tester);
    await tester.tap(find.byKey(MembershipKeys.primary));
    await tester.pumpAndSettle();

    expect(find.byKey(ScreenKeys.signIn), findsOneWidget);
    expect(store.buyCalls, 0);
  });

  testScreen('購買成功：呼叫商店、驗證後閘門解鎖並顯示提示', (tester) async {
    await pumpScreen(tester);
    await agree(tester);
    await tester.tap(find.byKey(MembershipKeys.primary));
    await tester.pump();

    expect(store.buyCalls, 1);
    expect(store.lastBought?.plan, MembershipPlan.yearly);
    // 購買進行中：按鈕停用。
    expect(primaryEnabled(tester), isFalse);

    store.emit([fakePurchase(receipt: 'jws-from-store')]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(api.verifyCalls.single.receipt, 'jws-from-store');
    expect(gate.isMember, isTrue);
    expect(store.completed, hasLength(1));
    expect(text('已開通會員'), findsOneWidget);
    // 已是會員：顯示橫幅與「管理訂閱」。
    expect(find.byKey(MembershipKeys.memberBanner), findsOneWidget);
    expect(text('管理訂閱'), findsOneWidget);
  });

  testScreen('恢復購買：驗證成功就開通；找不到就提示', (tester) async {
    store.restoreWith = const [];
    api.status = MembershipStatus.free;
    await pumpScreen(tester);
    await tester.tap(find.byKey(MembershipKeys.restore));
    await tester.pumpAndSettle();
    expect(store.restoreCalls, 1);
    expect(text('找不到可恢復的訂閱'), findsOneWidget);
    expect(gate.isMember, isFalse);

    // 這次商店重送一筆交易。
    api.status = activeYearly();
    store.restoreWith = [
      fakePurchase(status: StorePurchaseStatus.restored, receipt: 'old'),
    ];
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(MembershipKeys.restore));
    await tester.pumpAndSettle();
    expect(gate.isMember, isTrue);
    expect(api.verifyCalls.single.receipt, 'old');
  });

  testScreen('已是會員：橫幅顯示到期日，管理訂閱開啟商店網址', (tester) async {
    gate.applyServerStatus(activeYearly(expiresAt: DateTime.utc(2027, 12, 25)));
    await pumpScreen(tester);

    expect(find.byKey(MembershipKeys.memberBanner), findsOneWidget);
    expect(find.textContaining('已是會員，到期日'), findsOneWidget);
    expect(find.byKey(MembershipKeys.agree), findsNothing);
    expect(primaryEnabled(tester), isTrue);

    await tester.tap(find.byKey(MembershipKeys.primary));
    await tester.pump();
    expect(opened, [Uri.parse(MembershipConfig.appleManageUrl)]);
    expect(store.buyCalls, 0);
  });

  testScreen('底部連結：會員協議與隱私政策開啟網址', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.byKey(MembershipKeys.terms));
    await tester.tap(find.byKey(MembershipKeys.autoRenew));
    await tester.tap(find.byKey(MembershipKeys.privacy));
    await tester.pump();
    expect(opened, [
      Uri.parse(MembershipConfig.termsUrl),
      Uri.parse(MembershipConfig.termsUrl),
      Uri.parse(privacyPolicyUrl),
    ]);
  });

  testScreen('常見問題對話框有三組問答，可以關閉', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.byKey(MembershipKeys.faq));
    await tester.pumpAndSettle();

    expect(find.byKey(MembershipKeys.faqDialog), findsOneWidget);
    expect(text('怎麼取消訂閱？'), findsOneWidget);
    expect(text('試用結束會怎樣？'), findsOneWidget);
    expect(text('換手機怎麼恢復？'), findsOneWidget);

    await tester.tap(text('關閉'));
    await tester.pumpAndSettle();
    expect(find.byKey(MembershipKeys.faqDialog), findsNothing);
  });

  testScreen('購買被拒（409）：顯示已綁定其他帳號', (tester) async {
    api.error = const ApiException(409, 'subscription_owned_by_other_account');
    await pumpScreen(tester);
    await agree(tester);
    await tester.tap(find.byKey(MembershipKeys.primary));
    await tester.pump();
    store.emit([fakePurchase()]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(text('此訂閱已綁定其他帳號'), findsOneWidget);
    expect(gate.isMember, isFalse);
  });
}
