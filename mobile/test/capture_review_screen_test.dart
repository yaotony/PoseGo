import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/camera/camera_service.dart';
import 'package:posego/core/capture/gallery_access.dart';
import 'package:posego/core/capture/photo_store.dart';
import 'package:posego/features/capture/capture_review_screen.dart';

import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

/// 可指定哪一步失敗的相簿假實作。
class _Gallery extends StubGalleryAccess {
  _Gallery({
    this.alreadyAllowed = true,
    this.grantOnRequest = true,
    this.saveFailure,
  });

  /// [hasAccess] 的結果（已經允許過）。
  bool alreadyAllowed;

  /// 請求權限時使用者是否允許。
  bool grantOnRequest;

  GallerySaveFailure? saveFailure;

  @override
  Future<bool> hasAccess() async => alreadyAllowed;

  @override
  Future<bool> requestAccess() async {
    requestCalls++;
    alreadyAllowed = grantOnRequest;
    return grantOnRequest;
  }

  @override
  Future<void> save(String path) async {
    final failure = saveFailure;
    if (failure != null) throw GallerySaveException(failure);
    saved.add(path);
  }
}

void main() {
  late GoRouter router;
  late InMemoryPhotoStore store;
  late _Gallery gallery;

  final photos = [
    for (var i = 1; i <= 3; i++)
      CapturedPhoto(
        id: 'shot-$i',
        capturedAt: DateTime.utc(2026, 12, 25, 10, 0, i),
        filePath: '/nonexistent/posego-test/shot-$i.jpg',
      ),
  ];

  setUp(() {
    store = InMemoryPhotoStore(initial: photos);
    gallery = _Gallery();
  });

  tearDown(() => router.dispose());

  Future<void> pumpReview(
    WidgetTester tester, {
    List<CapturedPhoto>? shown,
  }) async {
    useZhTwPhone(tester);
    router = createAppRouter(initialLocation: Routes.home);
    await tester.pumpWidget(
      PoseGoApp(
        services: fakeServices(photoStore: store, galleryAccess: gallery),
        router: router,
      ),
    );
    await tester.pumpAndSettle();
    unawaited(router.push(Routes.captureReview, extra: shown ?? photos));
    await tester.pumpAndSettle();
  }

  Finder page(int n) => find.bySemanticsLabel('第 $n 張，共 3 張');

  group('瀏覽', () {
    testWidgets('依拍攝順序顯示，可左右滑動並更新張數', (tester) async {
      await pumpReview(tester);
      expect(find.byKey(ScreenKeys.captureReview), findsOneWidget);
      expect(find.text('檢視連拍'), findsOneWidget);
      expect(find.text('1 / 3'), findsOneWidget);
      expect(page(1), findsOneWidget);

      await tester.drag(
        find.byKey(CaptureReviewKeys.pages),
        const Offset(-400, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);
      expect(page(2), findsOneWidget);

      await tester.drag(
        find.byKey(CaptureReviewKeys.pages),
        const Offset(-400, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('3 / 3'), findsOneWidget);

      await tester.drag(
        find.byKey(CaptureReviewKeys.pages),
        const Offset(400, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);
    });

    testWidgets('照片檔讀不到時顯示替代文字，不會丟錯', (tester) async {
      await pumpReview(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('無法顯示這張照片'), findsWidgets);
    });

    testWidgets('沒有照片時顯示說明', (tester) async {
      await pumpReview(tester, shown: const []);
      expect(find.byKey(CaptureReviewKeys.empty), findsOneWidget);
      expect(find.text('沒有照片可以檢視。'), findsOneWidget);
    });

    testWidgets('完成（關閉）回到上一頁', (tester) async {
      await pumpReview(tester);
      await tester.tap(find.byKey(CaptureReviewKeys.done));
      await tester.pumpAndSettle();
      expect(find.byKey(ScreenKeys.home), findsOneWidget);
    });
  });

  group('刪除', () {
    testWidgets('刪除要先確認；取消不會刪', (tester) async {
      await pumpReview(tester);
      await tester.tap(find.byKey(CaptureReviewKeys.delete));
      await tester.pumpAndSettle();
      expect(find.text('刪除這張照片？'), findsOneWidget);

      await tester.tap(find.byKey(CaptureReviewKeys.deleteCancel));
      await tester.pumpAndSettle();
      expect(find.text('刪除這張照片？'), findsNothing);
      expect(find.text('1 / 3'), findsOneWidget);
      expect(store.photos, hasLength(3));
    });

    testWidgets('確認後刪掉目前這張，其餘照片順序不變', (tester) async {
      await pumpReview(tester);
      await tester.drag(
        find.byKey(CaptureReviewKeys.pages),
        const Offset(-400, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);

      await tester.tap(find.byKey(CaptureReviewKeys.delete));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(CaptureReviewKeys.deleteConfirm));
      await tester.pumpAndSettle();

      expect(store.photos.map((p) => p.id), ['shot-1', 'shot-3']);
      expect(find.textContaining('/ 2'), findsOneWidget);
    });

    testWidgets('刪到最後一張後回到上一頁', (tester) async {
      store = InMemoryPhotoStore(initial: photos.take(1));
      await pumpReview(tester, shown: photos.take(1).toList());

      await tester.tap(find.byKey(CaptureReviewKeys.delete));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(CaptureReviewKeys.deleteConfirm));
      await tester.pumpAndSettle();

      expect(store.photos, isEmpty);
      expect(find.byKey(ScreenKeys.home), findsOneWidget);
    });
  });

  group('存進相簿', () {
    testWidgets('已有權限：直接存目前這張，按鈕變成已存進相簿', (tester) async {
      await pumpReview(tester);
      await tester.tap(find.byKey(CaptureReviewKeys.save));
      await tester.pumpAndSettle();

      expect(gallery.saved, ['/nonexistent/posego-test/shot-1.jpg']);
      expect(gallery.requestCalls, 0);
      expect(find.text('已存進相簿。'), findsOneWidget);
      expect(find.text('已存進相簿'), findsOneWidget);
      final button = tester.widget<ButtonStyleButton>(
        find.byKey(CaptureReviewKeys.save),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('第一次存：先說明用途，同意後才請求系統權限，允許後存檔', (tester) async {
      gallery = _Gallery(alreadyAllowed: false);
      await pumpReview(tester);
      await tester.tap(find.byKey(CaptureReviewKeys.save));
      await tester.pumpAndSettle();

      expect(find.text('存進相簿需要你的允許'), findsOneWidget);
      expect(find.textContaining('不會讀取相簿裡的其他照片'), findsOneWidget);
      expect(gallery.requestCalls, 0);

      await tester.tap(find.byKey(CaptureReviewKeys.rationaleContinue));
      await tester.pumpAndSettle();
      expect(gallery.requestCalls, 1);
      expect(gallery.saved, hasLength(1));
    });

    testWidgets('在說明對話框按取消：不請求權限也不存檔', (tester) async {
      gallery = _Gallery(alreadyAllowed: false);
      await pumpReview(tester);
      await tester.tap(find.byKey(CaptureReviewKeys.save));
      await tester.pumpAndSettle();

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(gallery.requestCalls, 0);
      expect(gallery.saved, isEmpty);
    });

    testWidgets('權限被拒絕：說明照片仍保留，可前往設定', (tester) async {
      gallery = _Gallery(alreadyAllowed: false, grantOnRequest: false);
      await pumpReview(tester);
      await tester.tap(find.byKey(CaptureReviewKeys.save));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(CaptureReviewKeys.rationaleContinue));
      await tester.pumpAndSettle();

      expect(find.text('沒有存進相簿的權限'), findsOneWidget);
      expect(find.textContaining('照片仍保留在姿拍裡'), findsOneWidget);
      expect(gallery.saved, isEmpty);

      await tester.tap(find.byKey(CaptureReviewKeys.deniedOpenSettings));
      await tester.pumpAndSettle();
      expect(gallery.openSettingsCalls, 1);
      // 照片還在，可以再試。
      expect(store.photos, hasLength(3));
      final button = tester.widget<ButtonStyleButton>(
        find.byKey(CaptureReviewKeys.save),
      );
      expect(button.onPressed, isNotNull);
    });

    testWidgets('拒絕後選「稍後再說」不會開設定', (tester) async {
      gallery = _Gallery(alreadyAllowed: false, grantOnRequest: false);
      await pumpReview(tester);
      await tester.tap(find.byKey(CaptureReviewKeys.save));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(CaptureReviewKeys.rationaleContinue));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(CaptureReviewKeys.deniedLater));
      await tester.pumpAndSettle();
      expect(gallery.openSettingsCalls, 0);
      expect(find.text('沒有存進相簿的權限'), findsNothing);
    });

    testWidgets('儲存空間不足：提示且可再試', (tester) async {
      gallery = _Gallery(saveFailure: GallerySaveFailure.noSpace);
      await pumpReview(tester);
      await tester.tap(find.byKey(CaptureReviewKeys.save));
      await tester.pumpAndSettle();

      expect(find.text('手機儲存空間不足，沒有存進相簿。'), findsOneWidget);
      final button = tester.widget<ButtonStyleButton>(
        find.byKey(CaptureReviewKeys.save),
      );
      expect(button.onPressed, isNotNull);
    });
  });
}
