import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/core/camera/camera_service.dart';
import 'package:posego/core/capture/photo_store.dart';
import 'package:posego/features/me/me_screen.dart';

import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

void main() {
  late GoRouter router;

  tearDown(() => router.dispose());

  Future<void> pumpMe(WidgetTester tester, PhotoStore store) async {
    useZhTwPhone(tester);
    router = createAppRouter(initialLocation: Routes.myPhotos);
    await tester.pumpWidget(
      PoseGoApp(
        services: fakeServices(photoStore: store),
        router: router,
      ),
    );
    await tester.pumpAndSettle();
  }

  InMemoryPhotoStore storeWith(int n) => InMemoryPhotoStore(
    initial: [
      for (var i = 1; i <= n; i++)
        CapturedPhoto(
          id: 'shot-$i',
          capturedAt: DateTime.utc(2026, 12, 25),
          filePath: '/private/shot-$i.jpg',
        ),
    ],
  );

  testWidgets('顯示本機照片張數，確認後清除', (tester) async {
    final store = storeWith(4);
    await pumpMe(tester, store);
    // 項目在清單下方，先捲到它（#87 之後「我的」頁多了一列）。
    await tester.scrollUntilVisible(find.byKey(MeKeys.clearPhotos), 200);
    await tester.pumpAndSettle();
    expect(find.text('清除本機照片'), findsOneWidget);
    expect(find.textContaining('目前有 4 張'), findsOneWidget);

    await tester.tap(find.byKey(MeKeys.clearPhotos));
    await tester.pumpAndSettle();
    expect(find.text('清除所有本機照片？'), findsOneWidget);
    expect(find.textContaining('4 張照片'), findsOneWidget);

    await tester.tap(find.byKey(MeKeys.clearConfirm));
    await tester.pumpAndSettle();
    expect(await store.count(), 0);
    expect(find.text('已清除 4 張照片。'), findsOneWidget);
    expect(find.text('目前沒有照片'), findsOneWidget);
  });

  testWidgets('取消不會清除', (tester) async {
    final store = storeWith(2);
    await pumpMe(tester, store);
    await tester.scrollUntilVisible(find.byKey(MeKeys.clearPhotos), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(MeKeys.clearPhotos));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(MeKeys.clearCancel));
    await tester.pumpAndSettle();

    expect(await store.count(), 2);
    expect(find.text('清除所有本機照片？'), findsNothing);
  });

  testWidgets('沒有照片時項目停用', (tester) async {
    await pumpMe(tester, storeWith(0));
    await tester.scrollUntilVisible(find.byKey(MeKeys.clearPhotos), 200);
    await tester.pumpAndSettle();
    expect(find.text('目前沒有照片'), findsOneWidget);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(MeKeys.clearPhotos));
    await tester.pumpAndSettle();
    expect(find.text('清除所有本機照片？'), findsNothing);
  });
}
