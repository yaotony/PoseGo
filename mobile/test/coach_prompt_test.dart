import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/theme/posego_palette.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/di/app_services.dart';
import 'package:posego/core/pose/coach/coach_cue.dart';
import 'package:posego/core/pose/coach/pose_matcher.dart';
import 'package:posego/core/pose/pose_estimator.dart';
import 'package:posego/features/capture/capture_session_screen.dart';
import 'package:posego/features/capture/coach_prompt_controller.dart';
import 'package:posego/features/capture/live_pose_coach_controller.dart';
import 'package:posego/features/capture/live_pose_overlay.dart';

import 'helpers/coach_fakes.dart';
import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';
import 'helpers/pose_fakes.dart';

final _t0 = DateTime.utc(2026, 12, 25, 12);

/// 「靠牆張手」：[leftShoulder] 以外都照做。
BodyPoints wallArmsUp({double leftShoulder = 148}) => poseFromAngles(
  leftShoulder: leftShoulder,
  rightShoulder: 148,
  leftElbow: 172,
  rightElbow: 172,
  leftHip: 176,
  rightHip: 176,
  leftKnee: 174,
  rightKnee: 174,
);

void main() {
  group('CoachPromptController', () {
    void feed(
      CoachPromptController controller, {
      double leftShoulder = 148,
      LiveCoachStatus status = LiveCoachStatus.running,
    }) {
      var t = _t0;
      for (var i = 0; i < 12; i++) {
        controller.onLiveCoach(
          status: status,
          frame: frameOf(
            poseFromAngles(
              leftShoulder: leftShoulder,
              rightShoulder: 148,
              leftElbow: 172,
              rightElbow: 172,
              leftHip: 176,
              rightHip: 176,
              leftKnee: 174,
              rightKnee: 174,
            ),
            timestamp: t,
          ),
          threshold: 0.5,
        );
        t = t.add(const Duration(milliseconds: 33));
      }
    }

    test('已審核的參考姿勢：偏差時給一條提示', () {
      final controller = CoachPromptController()
        ..setReference(loadReviewedReferenceAsset('wall-arms-up'));
      addTearDown(controller.dispose);
      feed(controller, leftShoulder: 90);
      expect(controller.coachable, isTrue);
      expect(controller.cue, CoachCue.raiseLeftArm);
    });

    test('未審核的參考姿勢：再怎麼偏差都不出提示', () {
      final reference = loadReferenceAsset('garden-bench-relax');
      final controller = CoachPromptController()..setReference(reference);
      addTearDown(controller.dispose);
      feed(controller, leftShoulder: 10);
      expect(controller.coachable, isFalse);
      expect(controller.cue, isNull);
    });

    test('沒有參考檔：不出提示', () {
      final controller = CoachPromptController()..setReference(null);
      addTearDown(controller.dispose);
      feed(controller, leftShoulder: 10);
      expect(controller.cue, isNull);
    });

    test('AI 失效（暫停）時清掉提示，狀態沿用即時教練的暫停', () {
      final controller = CoachPromptController()
        ..setReference(loadReviewedReferenceAsset('wall-arms-up'));
      addTearDown(controller.dispose);
      feed(controller, leftShoulder: 90);
      expect(controller.cue, CoachCue.raiseLeftArm);
      controller.onLiveCoach(
        status: LiveCoachStatus.unavailable,
        frame: null,
        threshold: 0.5,
      );
      expect(controller.status.isPaused, isTrue);
      expect(controller.cue, isNull);
    });
  });

  group('拍攝畫面的提示區', () {
    late GoRouter router;
    tearDown(() => router.dispose());

    Future<void> pumpSession(
      WidgetTester tester, {
      required PoseEstimator estimator,
      String pose = 'wall-arms-up',
    }) async {
      router = createAppRouter(initialLocation: Routes.captureSessionFor(pose));
      useZhTwPhone(tester);
      await tester.pumpWidget(
        DefaultAssetBundle(
          bundle: _ReviewedReferenceBundle(rootBundle),
          child: PoseGoApp(
            services: AppServices(
              camera: RecordingCameraService(photoPath: '/tmp/p.jpg'),
              poseEstimator: estimator,
              cameraPermission: FakeCameraPermissionGateway(
                currentStatus: CameraPermissionStatus.granted,
              ),
              // 已同意裝置端辨識，不會被同意畫面擋住。
              consent: grantedConsentStore(),
            ),
            router: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> emitFor(
      WidgetTester tester,
      ControllablePoseEstimator estimator,
      BodyPoints points, {
      required DateTime from,
    }) async {
      var t = from;
      for (var i = 0; i < 12; i++) {
        estimator.emit(frameOf(points, timestamp: t));
        t = t.add(const Duration(milliseconds: 33));
      }
      await tester.pump();
    }

    Future<void> leave(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }

    testWidgets('已審核姿勢：偏差時顯示紅色修正提示，做到後換成「姿勢到位」', (tester) async {
      final estimator = ControllablePoseEstimator();
      await pumpSession(tester, estimator: estimator);
      expect(find.byKey(CaptureSessionKeys.coachAdjust), findsNothing);

      await emitFor(tester, estimator, wallArmsUp(leftShoulder: 90), from: _t0);
      expect(find.byKey(LivePoseOverlayKeys.skeleton), findsOneWidget);
      expect(find.byKey(CaptureSessionKeys.coachAdjust), findsOneWidget);
      expect(find.text('左手臂再抬高一點'), findsOneWidget);
      // 紅底提示用白字（對比 3.4:1，18px 900 屬大字）。
      final adjust = tester.widget<Text>(find.text('左手臂再抬高一點'));
      expect(adjust.style?.color, PoseGoPalette.sticker.stickerEdge);
      expect(find.bySemanticsLabel('要調整：左手臂再抬高一點'), findsOneWidget);

      await emitFor(
        tester,
        estimator,
        wallArmsUp(),
        from: _t0.add(const Duration(seconds: 1)),
      );
      expect(find.byKey(CaptureSessionKeys.coachAdjust), findsNothing);
      expect(find.byKey(CaptureSessionKeys.coachAchieved), findsOneWidget);
      expect(find.text('姿勢到位'), findsOneWidget);
      // 同時只顯示一條。
      expect(find.text('左手臂再抬高一點'), findsNothing);
      await leave(tester);
    });

    testWidgets('未審核姿勢：只畫骨架，不出提示', (tester) async {
      final estimator = ControllablePoseEstimator();
      await pumpSession(
        tester,
        estimator: estimator,
        pose: 'garden-bench-relax',
      );
      await emitFor(tester, estimator, wallArmsUp(leftShoulder: 10), from: _t0);
      expect(find.byKey(LivePoseOverlayKeys.skeleton), findsOneWidget);
      expect(find.byKey(CaptureSessionKeys.coachAdjust), findsNothing);
      expect(find.byKey(CaptureSessionKeys.coachAchieved), findsNothing);
      await leave(tester);
    });

    testWidgets('沒有參考檔的姿勢：只畫骨架，不出提示', (tester) async {
      final estimator = ControllablePoseEstimator();
      await pumpSession(tester, estimator: estimator, pose: 'beach-look-back');
      await emitFor(tester, estimator, wallArmsUp(leftShoulder: 10), from: _t0);
      expect(find.byKey(LivePoseOverlayKeys.skeleton), findsOneWidget);
      expect(find.byKey(CaptureSessionKeys.coachAdjust), findsNothing);
      await leave(tester);
    });

    testWidgets('開發用錄製：長按姿勢名牌，2 秒後把未審核的參考姿勢 JSON 放進剪貼簿', (tester) async {
      String? clipboard;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final estimator = ControllablePoseEstimator();
      await pumpSession(tester, estimator: estimator);

      await tester.longPress(find.byKey(CaptureSessionKeys.poseLabel));
      await tester.pump();
      expect(find.text('錄製參考姿勢中，請維持不動…'), findsOneWidget);
      await emitFor(tester, estimator, wallArmsUp(), from: _t0);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();

      expect(clipboard, isNotNull);
      final json = (jsonDecode(clipboard!) as Map).cast<String, Object?>();
      expect(json['slug'], 'wall-arms-up');
      expect(json['reviewed'], isFalse);
      expect(json['source'], 'device-recording');
      expect(find.text('已錄製 12 個畫面，參考姿勢 JSON 已複製到剪貼簿'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('辨識中 AI 失效：提示區改顯示「即時教練暫停」，不留舊提示', (tester) async {
      final estimator = ControllablePoseEstimator();
      await pumpSession(tester, estimator: estimator);
      await emitFor(tester, estimator, wallArmsUp(leftShoulder: 90), from: _t0);
      expect(find.byKey(CaptureSessionKeys.coachAdjust), findsOneWidget);

      estimator.fail(StateError('GPU delegate 掛了'));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(CaptureSessionKeys.coachAdjust), findsNothing);
      expect(find.byKey(LivePoseOverlayKeys.pausedHint), findsOneWidget);
      expect(find.text('即時教練暫停'), findsOneWidget);
      await leave(tester);
    });
  });
}

/// 參考姿勢檔目前都是未審核；這個 bundle 把 `assets/poses/references/*.json`
/// 在測試中視為已審核，驗證畫面在「有已審核姿勢」時的提示行為。
class _ReviewedReferenceBundle extends CachingAssetBundle {
  _ReviewedReferenceBundle(this._inner);

  final AssetBundle _inner;

  @override
  Future<ByteData> load(String key) async {
    final data = await _inner.load(key);
    if (!key.startsWith('assets/poses/references/') ||
        key.contains('garden-bench-relax')) {
      return data; // 範例檔維持未審核，供「未審核不出提示」的測試使用
    }
    final json =
        (jsonDecode(utf8.decode(data.buffer.asUint8List())) as Map)
            .cast<String, Object?>()
          ..['reviewed'] = true
          ..['reviewedBy'] = 'test'
          ..['reviewedAt'] = '2026-12-25';
    return ByteData.sublistView(utf8.encode(jsonEncode(json)));
  }
}
