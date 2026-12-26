import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/camera/camera_focus.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/camera/camera_service.dart';
import 'package:posego/features/capture/capture_focus_layer.dart';
import 'package:posego/features/capture/live_pose_overlay.dart';

import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

/// 支援手點對焦與亮度的假相機，記錄每次呼叫。
class FocusCameraService extends StubCameraService
    implements FocusExposureCapable {
  FocusCameraService({this.range = const ExposureRange(-2, 2), this.aspect});

  final ExposureRange range;
  final double? aspect;
  final focusCalls = <Offset>[];
  final evCalls = <double>[];
  int resets = 0;

  @override
  bool get canFocus => isInitialized;

  @override
  double? get previewAspectRatio => aspect;

  @override
  Future<void> focusAt(Offset point) async => focusCalls.add(point);

  @override
  Future<ExposureRange> exposureRange() async => range;

  @override
  Future<void> setExposureOffset(double ev) async => evCalls.add(ev);

  @override
  Future<void> resetFocusExposure() async => resets++;
}

void main() {
  test('canvasToImagePoint 是 project 的反運算（cover 裁切、置中）', () {
    const size = Size(390, 844);
    for (final aspect in [null, 3 / 4, 9 / 16]) {
      for (final p in const [
        Offset(0.5, 0.5),
        Offset(0.2, 0.7),
        Offset(0.9, 0.1),
      ]) {
        final canvas = LivePoseSkeletonPainter.project(
          p.dx,
          p.dy,
          size,
          aspect,
        );
        final back = canvasToImagePoint(canvas, size, aspect);
        expect(back.dx, closeTo(p.dx, 1e-6), reason: '$aspect $p');
        expect(back.dy, closeTo(p.dy, 1e-6), reason: '$aspect $p');
      }
    }
    // 超出影像範圍（cover 裁掉的部分）會被截在 0～1。
    final clamped = canvasToImagePoint(const Offset(0, 0), size, 9 / 16);
    expect(clamped.dx, greaterThanOrEqualTo(0));
    expect(clamped.dy, greaterThanOrEqualTo(0));
  });

  group('拍攝畫面', () {
    late GoRouter router;

    setUp(
      () => router = createAppRouter(initialLocation: Routes.captureSession),
    );
    tearDown(() => router.dispose());

    Future<void> pump(WidgetTester tester, CameraService camera) async {
      useZhTwPhone(tester);
      await tester.pumpWidget(
        PoseGoApp(
          services: fakeServices(
            camera: camera,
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

    testWidgets('點預覽：對該點對焦與測光，出現對焦框與亮度滑桿；拖曳滑桿改 EV；一段時間後消失', (tester) async {
      final camera = FocusCameraService(aspect: 3 / 4);
      await pump(tester, camera);

      await tester.tapAt(const Offset(100, 300));
      await tester.pump();
      await tester.pump();
      expect(camera.focusCalls, hasLength(1));
      final expected = canvasToImagePoint(
        const Offset(100, 300),
        const Size(390, 844),
        3 / 4,
      );
      expect(camera.focusCalls.single.dx, closeTo(expected.dx, 1e-6));
      expect(camera.focusCalls.single.dy, closeTo(expected.dy, 1e-6));
      expect(find.byKey(CaptureFocusKeys.box), findsOneWidget);
      expect(find.byKey(CaptureFocusKeys.exposure), findsOneWidget);

      final slider = tester.widget<Slider>(
        find.byKey(CaptureFocusKeys.exposure),
      );
      expect(slider.min, -2);
      expect(slider.max, 2);
      slider.onChanged!(1.5);
      await tester.pump();
      expect(camera.evCalls, [1.5]);

      // 對焦框 1.5 秒後淡出，滑桿 2.5 秒後隱藏。
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(CaptureFocusKeys.exposure), findsNothing);
      final box = tester.widget<AnimatedOpacity>(
        find.ancestor(
          of: find.byKey(CaptureFocusKeys.box),
          matching: find.byType(AnimatedOpacity),
        ),
      );
      expect(box.opacity, 0);
    });

    testWidgets('曝光範圍固定時只有對焦框，沒有滑桿', (tester) async {
      final camera = FocusCameraService(range: const ExposureRange(0, 0));
      await pump(tester, camera);
      await tester.tapAt(const Offset(200, 400));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(CaptureFocusKeys.box), findsOneWidget);
      expect(find.byKey(CaptureFocusKeys.exposure), findsNothing);
    });

    testWidgets('stub 相機不支援：點預覽什麼都不顯示，也不會出錯', (tester) async {
      await pump(tester, StubCameraService());
      await tester.tapAt(const Offset(200, 400));
      await tester.pump();
      expect(find.byKey(CaptureFocusKeys.box), findsNothing);
      expect(find.byKey(CaptureFocusKeys.exposure), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
