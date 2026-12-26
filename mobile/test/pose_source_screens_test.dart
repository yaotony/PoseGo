import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/features/gallery/gallery_screen.dart';
import 'package:posego/features/home/home_screen.dart';
import 'package:posego/features/pose_detail/pose_detail_screen.dart';
import 'package:posego/shared/poses/pose.dart';
import 'package:posego/shared/poses/pose_source.dart';
import 'package:posego/shared/poses/pose_source_banner.dart';

import 'helpers/fake_pose_api.dart';
import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

void main() {
  late GoRouter router;
  late FakePoseApiClient api;

  setUp(() {
    router = createAppRouter(initialLocation: Routes.settings);
    api = FakePoseApiClient();
  });
  tearDown(() => router.dispose());

  Future<void> pumpApp(
    WidgetTester tester, {
    PoseSourceController? poseSource,
  }) async {
    useZhTwPhone(tester);
    await tester.pumpWidget(
      PoseGoApp(
        services: fakeServices(poseApi: api),
        router: router,
        poseSource: poseSource,
      ),
    );
    await tester.pumpAndSettle();
  }

  /// 資料來源開關在設定頁的「資料」段（#94），要先捲到它。
  Future<void> revealToggle(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.byKey(PoseSourceKeys.toggle),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(PoseSourceKeys.toggle));
    await tester.pumpAndSettle();
  }

  Future<void> toggleCloud(WidgetTester tester) async {
    await revealToggle(tester);
    await tester.tap(find.byKey(PoseSourceKeys.toggle));
    await tester.pumpAndSettle();
  }

  Future<void> goTo(WidgetTester tester, String location) async {
    router.go(location);
    await tester.pumpAndSettle();
  }

  testWidgets('預設是本機 catalog：開關關閉，圖鑑顯示本機姿勢名，不打 API', (tester) async {
    await pumpApp(tester);
    await revealToggle(tester);

    expect(
      tester.widget<SwitchListTile>(find.byKey(PoseSourceKeys.toggle)).value,
      isFalse,
    );
    expect(find.text('目前使用內建的姿勢圖鑑，離線也能用。'), findsOneWidget);
    await goTo(tester, Routes.gallery);
    expect(find.text('海邊回眸'), findsOneWidget);
    expect(find.byKey(PoseSourceKeys.loading), findsNothing);
    expect(find.byKey(PoseSourceKeys.fallback), findsNothing);
    expect(api.listCalls, 0);
  });

  testWidgets('開啟雲端姿勢資料後，圖鑑與首頁顯示 API 的姿勢', (tester) async {
    await pumpApp(tester);
    await toggleCloud(tester);

    expect(
      tester.widget<SwitchListTile>(find.byKey(PoseSourceKeys.toggle)).value,
      isTrue,
    );
    expect(api.listCalls, 1);

    await goTo(tester, Routes.gallery);
    expect(find.byKey(ScreenKeys.gallery), findsOneWidget);
    expect(find.text('${cloudNamePrefix}beach-look-back'), findsOneWidget);
    expect(find.text('海邊回眸'), findsNothing);
    expect(find.byKey(PoseSourceKeys.fallback), findsNothing);

    await goTo(tester, Routes.home);
    expect(find.byKey(ScreenKeys.home), findsOneWidget);
    expect(find.text('${cloudNamePrefix}beach-look-back'), findsOneWidget);

    // 關掉開關，回到本機內容。
    await goTo(tester, Routes.settings);
    await toggleCloud(tester);
    await goTo(tester, Routes.gallery);
    expect(find.text('海邊回眸'), findsOneWidget);
  });

  testWidgets('API 載入中顯示進度，載入完成後消失', (tester) async {
    api.listGate = Completer<void>();
    await pumpApp(tester);
    await revealToggle(tester);
    await tester.tap(find.byKey(PoseSourceKeys.toggle));
    await tester.pump();
    // 載入中的進度圈會一直轉，不能用 pumpAndSettle。
    router.go(Routes.gallery);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byKey(PoseSourceKeys.loading), findsOneWidget);
    expect(find.text('正在載入姿勢…'), findsOneWidget);

    api.listGate!.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(PoseSourceKeys.loading), findsNothing);
    expect(find.text('${cloudNamePrefix}beach-look-back'), findsOneWidget);
  });

  testWidgets('斷線：退回本機 catalog 並提示，重試成功後恢復雲端內容', (tester) async {
    api.failList = true;
    await pumpApp(tester);
    await toggleCloud(tester);

    await goTo(tester, Routes.gallery);
    expect(find.byKey(PoseSourceKeys.fallback), findsOneWidget);
    expect(find.text('連不上伺服器，已改用內建的姿勢圖鑑。'), findsOneWidget);
    expect(find.text('海邊回眸'), findsOneWidget, reason: '斷線時圖鑑仍可用本機內容');
    expect(find.byKey(GalleryKeys.pose('beach-look-back')), findsOneWidget);

    // 首頁同樣看得到提示。
    await goTo(tester, Routes.home);
    expect(find.byKey(PoseSourceKeys.fallback), findsOneWidget);

    await goTo(tester, Routes.gallery);
    api.failList = false;
    await tester.tap(find.byKey(PoseSourceKeys.retry));
    await tester.pumpAndSettle();
    expect(find.byKey(PoseSourceKeys.fallback), findsNothing);
    expect(find.text('${cloudNamePrefix}beach-look-back'), findsOneWidget);
  });

  testWidgets('提示可以關閉', (tester) async {
    api.failList = true;
    await pumpApp(tester);
    await toggleCloud(tester);
    await goTo(tester, Routes.gallery);

    await tester.tap(find.byKey(PoseSourceKeys.dismiss));
    await tester.pumpAndSettle();
    expect(find.byKey(PoseSourceKeys.fallback), findsNothing);
    expect(find.text('海邊回眸'), findsOneWidget);
  });

  group('詳情', () {
    Future<PoseSourceController> pumpDetail(
      WidgetTester tester,
      String slug,
    ) async {
      final source = PoseSourceController(
        api: api,
        initialMode: PoseSourceMode.api,
      );
      addTearDown(source.dispose);
      await pumpApp(tester, poseSource: source);
      router.push(Routes.poseDetail(slug));
      await tester.pumpAndSettle();
      return source;
    }

    testWidgets('API 來源：顯示雲端的姿勢名與各段說明', (tester) async {
      await pumpDetail(tester, 'beach-look-back');

      expect(find.byKey(ScreenKeys.poseDetail), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(PoseDetailKeys.name)).data,
        '${cloudNamePrefix}beach-look-back',
      );
      expect(find.textContaining(cloudHeadText), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(PoseDetailKeys.safety), 300);
      expect(find.text('雲端的安全注意'), findsOneWidget);
      expect(find.byKey(PoseSourceKeys.fallback), findsNothing);
      expect(api.detailCalls, 1);
    });

    testWidgets('API 來源：詳情取不到時退回本機內容並提示', (tester) async {
      api.failDetail = true;
      await pumpDetail(tester, 'beach-look-back');

      expect(find.byKey(PoseDetailKeys.loading), findsNothing);
      expect(tester.widget<Text>(find.byKey(PoseDetailKeys.name)).data, '海邊回眸');
      expect(find.byKey(PoseSourceKeys.fallback), findsOneWidget);
      expect(find.text('連不上伺服器，這個姿勢改顯示內建內容。'), findsOneWidget);
      expect(find.textContaining(cloudHeadText), findsNothing);
      // 仍可從詳情進入拍攝。
      expect(find.byKey(PoseDetailKeys.capture), findsOneWidget);
    });

    testWidgets('API 來源：詳情載入中顯示進度', (tester) async {
      final gate = Completer<void>();
      final slowApi = _SlowDetailApi(gate.future);
      final source = PoseSourceController(
        api: slowApi,
        initialMode: PoseSourceMode.api,
      );
      addTearDown(source.dispose);
      useZhTwPhone(tester);
      await tester.pumpWidget(
        PoseGoApp(
          services: fakeServices(poseApi: slowApi),
          router: router,
          poseSource: source,
        ),
      );
      await tester.pumpAndSettle();
      router.push(Routes.poseDetail('beach-look-back'));
      await tester.pump();
      await tester.pump();

      expect(find.byKey(PoseDetailKeys.loading), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(PoseDetailKeys.loading), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(PoseDetailKeys.name)).data,
        '${cloudNamePrefix}beach-look-back',
      );
    });

    testWidgets('API 沒有的姿勢 id 顯示找不到', (tester) async {
      await pumpDetail(tester, 'not-a-pose');
      expect(find.byKey(PoseDetailKeys.notFound), findsOneWidget);
    });
  });

  testWidgets('首頁在 API 模式也能開啟詳情', (tester) async {
    final source = PoseSourceController(
      api: api,
      initialMode: PoseSourceMode.api,
    );
    addTearDown(source.dispose);
    router.go(Routes.home);
    await pumpApp(tester, poseSource: source);

    await tester.tap(find.byKey(HomeKeys.pose('beach-look-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.poseDetail), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(PoseDetailKeys.name)).data,
      '${cloudNamePrefix}beach-look-back',
    );
  });
}

/// 詳情請求要等 [gate] 才回應。
class _SlowDetailApi extends FakePoseApiClient {
  _SlowDetailApi(this.gate);

  final Future<void> gate;

  @override
  Future<Pose> fetchDetail(Pose pose) async {
    await gate;
    return super.fetchDetail(pose);
  }
}
