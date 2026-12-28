import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/features/capture/capture_session_screen.dart';
import 'package:posego/features/capture/pose_target.dart';
import 'package:posego/shared/poses/pose_catalog.dart';
import 'package:posego/shared/poses/pose_landmarks.dart';

import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

/// 讀不到資產的 bundle，模擬沒有關鍵點。
class _EmptyBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      throw FlutterError('no asset: $key');
}

void main() {
  late GoRouter router;
  late PoseLandmarksStore realStore;

  setUp(() {
    realStore = PoseLandmarksStore();
    CaptureSessionScreen.landmarksStore = realStore;
  });
  tearDown(() {
    router.dispose();
    CaptureSessionScreen.landmarksStore = PoseLandmarksStore();
  });

  Future<void> pumpSession(WidgetTester tester, String slug) async {
    useZhTwPhone(tester);
    router = createAppRouter(initialLocation: Routes.captureSessionFor(slug));
    // 關鍵點是真的檔案 I/O，widget 測試的假非同步環境裡不會完成，先用 runAsync 載好。
    await tester.runAsync(() => CaptureSessionScreen.landmarksStore.load());
    await tester.pumpWidget(
      PoseGoApp(
        services: fakeServices(
          gateway: FakeCameraPermissionGateway(
            currentStatus: CameraPermissionStatus.granted,
          ),
        ),
        router: router,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
  }

  PoseTargetPainter targetPainter(WidgetTester tester) {
    final paint = tester.widget<CustomPaint>(
      find.byKey(CaptureSessionKeys.skeleton),
    );
    return paint.painter! as PoseTargetPainter;
  }

  testWidgets('單人姿勢顯示由該姿勢關鍵點產生的目標', (tester) async {
    await pumpSession(tester, 'beach-wave-skirt-lift');
    expect(find.byKey(CaptureSessionKeys.skeleton), findsOneWidget);
    final expected = (await tester.runAsync(
      () => realStore.of('beach-wave-skirt-lift'),
    ))!;
    // 與詳情頁用同一份資料。
    expect(identical(targetPainter(tester).landmarks, expected), isTrue);
  });

  testWidgets('兩個不同的單人姿勢，目標形狀不同', (tester) async {
    await pumpSession(tester, 'beach-wave-skirt-lift');
    final a = targetPainter(tester).landmarks;
    await tester.pumpWidget(const SizedBox());
    router.dispose();
    await pumpSession(tester, 'beach-look-back');
    final b = targetPainter(tester).landmarks;
    expect(identical(a, b), isFalse);
    const size = Size(120, 170);
    final shapeA = PoseTargetGeometry.fit(a, size)!;
    final shapeB = PoseTargetGeometry.fit(b, size)!;
    expect(shapeA.segments, isNot(equals(shapeB.segments)));
  });

  for (final slug in [
    'beach-duo-hand-walk', // 2 人
    'beach-group-jump-line', // 3 人以上
    'gesture-finger-heart', // 手勢場景的多人姿勢
  ]) {
    testWidgets('多人姿勢 $slug 不顯示姿勢目標，其他功能照常', (tester) async {
      expect(PoseCatalog.byId(slug)!.people, greaterThan(1));
      await pumpSession(tester, slug);
      expect(find.byKey(CaptureSessionKeys.skeleton), findsNothing);
      expect(find.byKey(CaptureSessionKeys.compositionOverlay), findsOneWidget);
      expect(find.byKey(CaptureSessionKeys.shutter), findsOneWidget);
    });
  }

  testWidgets('找不到關鍵點時不顯示目標，也不退回固定火柴人', (tester) async {
    CaptureSessionScreen.landmarksStore = PoseLandmarksStore(
      bundle: _EmptyBundle(),
    );
    await pumpSession(tester, 'beach-look-back');
    expect(find.byKey(CaptureSessionKeys.skeleton), findsNothing);
    expect(find.byKey(CaptureSessionKeys.compositionOverlay), findsOneWidget);
    expect(find.byKey(CaptureSessionKeys.shutter), findsOneWidget);
  });
}
