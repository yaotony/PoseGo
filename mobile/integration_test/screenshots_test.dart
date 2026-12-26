/// 在模擬器上走過每個畫面並截圖，產生 docs/TEST_REPORT.md 用的圖（#91）。
///
/// 用法（repo 根目錄 mobile/）：
///   fvm flutter drive --driver=test_driver/integration_test.dart \
///     --target=integration_test/screenshots_test.dart -d <模擬器 id>
/// 截圖存到 docs/screenshots/。模擬器沒有相機，拍攝畫面會顯示「相機打不開」。
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:posego/features/capture/capture_controls.dart';
import 'package:posego/features/capture/capture_session_screen.dart';
import 'package:posego/features/guide/composition_guide_screen.dart';
import 'package:posego/features/home/home_screen.dart';
import 'package:posego/features/me/me_screen.dart';
import 'package:posego/features/pose_detail/pose_detail_screen.dart';
import 'package:posego/features/shell/app_shell.dart';
import 'package:posego/main.dart' as app;
import 'package:posego/core/capture/composition_guide_settings.dart';
import 'package:posego/shared/poses/pose_filter.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    await binding.takeScreenshot(name);
  }

  Future<void> scrollTo(
    WidgetTester tester,
    Finder finder, {
    double delta = 300,
  }) async {
    await tester.scrollUntilVisible(finder, delta, maxScrolls: 60);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
  }

  testWidgets('走過所有畫面並截圖', (tester) async {
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 2));

    // 首頁
    await shot(tester, 'home');
    await tap(
      tester,
      find.byKey(HomeKeys.filterKeys.people(PeopleFilter.soloMale)),
    );
    await shot(tester, 'home-filter');
    await tap(
      tester,
      find.byKey(HomeKeys.filterKeys.people(PeopleFilter.soloFemale)),
    );

    // 構圖指南
    await tap(tester, find.byKey(HomeKeys.guide));
    await shot(tester, 'guide-top');
    await scrollTo(tester, find.byKey(CompositionGuideKeys.section('framing')));
    await shot(tester, 'guide-framing');
    await scrollTo(
      tester,
      find.byKey(CompositionGuideKeys.tipImages('framing', 6)),
    );
    await shot(tester, 'guide-joints');
    await scrollTo(tester, find.byKey(CompositionGuideKeys.section('rules')));
    await shot(tester, 'guide-rules');
    await scrollTo(tester, find.byKey(CompositionGuideKeys.section('angle')));
    await shot(tester, 'guide-angle');
    await scrollTo(
      tester,
      find.byKey(CompositionGuideKeys.section('mistakes')),
    );
    await shot(tester, 'guide-mistakes');
    await tap(tester, find.byType(BackButton));

    // 圖鑑
    await tap(tester, find.byKey(NavKeys.gallery));
    await shot(tester, 'gallery');

    // 收藏
    await tap(tester, find.byKey(NavKeys.favorites));
    await shot(tester, 'favorites');

    // 我的
    await tap(tester, find.byKey(NavKeys.me));
    await shot(tester, 'me');
    await scrollTo(tester, find.byKey(MeScreenKeys.photoLocation));
    await shot(tester, 'me-consents');

    // 姿勢詳情
    await tap(tester, find.byKey(NavKeys.home));
    await tap(tester, find.byKey(HomeKeys.pose('beach-look-back')));
    await shot(tester, 'pose-detail');
    await scrollTo(tester, find.byKey(PoseDetailKeys.landmarkOverlay));
    await shot(tester, 'pose-detail-body');
    await scrollTo(tester, find.byKey(PoseDetailKeys.framingOverlay));
    await shot(tester, 'pose-detail-framing');
    await scrollTo(tester, find.byKey(PoseDetailKeys.framingGuide));
    await shot(tester, 'pose-detail-bottom');

    // 拍攝畫面（模擬器沒有相機，預覽為黑並顯示「相機打不開」）
    await tap(tester, find.byKey(PoseDetailKeys.capture));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    if (find
        .byKey(CaptureSessionKeys.photoLocationPrompt)
        .evaluate()
        .isNotEmpty) {
      await tap(tester, find.byKey(CaptureSessionKeys.photoLocationDecline));
    }
    await shot(tester, 'capture-session');
    await tap(
      tester,
      find.byKey(
        CaptureSessionKeys.compositionChip(CompositionMode.goldenSpiral),
      ),
    );
    await shot(tester, 'capture-spiral');
    await tester.drag(
      find.byKey(CaptureSessionKeys.compositionBar),
      const Offset(-250, 0),
    );
    await tester.pumpAndSettle();
    await tap(
      tester,
      find.byKey(
        CaptureSessionKeys.compositionChip(CompositionMode.frameInFrame),
      ),
    );
    await shot(tester, 'capture-frame');
    await tester.drag(
      find.byKey(CaptureSessionKeys.compositionBar),
      const Offset(-250, 0),
    );
    await tester.pumpAndSettle();
    await tap(
      tester,
      find.byKey(
        CaptureSessionKeys.compositionChip(CompositionMode.leadingLines),
      ),
    );
    await shot(tester, 'capture-leading');
    await tester.drag(
      find.byKey(CaptureSessionKeys.compositionBar),
      const Offset(400, 0),
    );
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(CaptureSessionKeys.compositionChip(null)));

    await tap(tester, find.byKey(CaptureControlKeys.settings));
    await shot(tester, 'capture-settings');
    await tap(tester, find.byKey(CaptureControlKeys.settingsDone));

    // 第一次拍照前的位置詢問（若這台模擬器已回答過就略過）
    await tester.tap(find.byKey(CaptureControlKeys.shutter));
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
    if (find
        .byKey(CaptureSessionKeys.photoLocationPrompt)
        .evaluate()
        .isNotEmpty) {
      await shot(tester, 'capture-gps-prompt');
      await tap(tester, find.byKey(CaptureSessionKeys.photoLocationDecline));
    }
    await tester.pumpAndSettle(const Duration(seconds: 1));
    if (find.byKey(CaptureControlKeys.cancelCountdown).evaluate().isNotEmpty) {
      await shot(tester, 'capture-countdown');
      await tap(tester, find.byKey(CaptureControlKeys.cancelCountdown));
    }
  });
}
