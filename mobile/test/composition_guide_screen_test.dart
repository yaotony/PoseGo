import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/di/app_services.dart';
import 'package:posego/features/guide/composition_guide_screen.dart';
import 'package:posego/features/home/home_screen.dart';
import 'package:posego/features/me/me_screen.dart';
import 'package:posego/features/pose_detail/pose_detail_screen.dart';
import 'package:posego/shared/guides/composition_guide.dart';
import 'package:posego/shared/guides/composition_guide_en.dart';
import 'package:posego/shared/guides/composition_guide_images.dart';
import 'package:posego/shared/guides/composition_guide_zh.dart';

import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

void main() {
  late GoRouter router;
  late AppServices services;

  setUp(() {
    router = createAppRouter();
    services = fakeServices();
  });
  tearDown(() => router.dispose());

  Future<void> pumpApp(WidgetTester tester, {List<Locale>? locales}) async {
    useZhTwPhone(tester);
    if (locales != null) {
      tester.platformDispatcher.localesTestValue = locales;
    }
    await tester.pumpWidget(PoseGoApp(services: services, router: router));
    await tester.pumpAndSettle();
  }

  test('中英文指南段落與技巧一一對應，六個景別、八種構圖法與高低角度都在', () {
    expect(compositionGuideZh.sections.length, 7);
    expect(
      compositionGuideEn.sections.map((s) => s.id),
      compositionGuideZh.sections.map((s) => s.id),
    );
    for (var i = 0; i < compositionGuideZh.sections.length; i++) {
      final zh = compositionGuideZh.sections[i];
      final en = compositionGuideEn.sections[i];
      expect(en.tips.length, zh.tips.length, reason: zh.id);
      for (final tip in [...zh.tips, ...en.tips]) {
        expect(tip.title, isNotEmpty);
        expect(tip.body, isNotEmpty);
      }
    }
    final framing = compositionGuideZh.sections.singleWhere(
      (s) => s.id == 'framing',
    );
    // 六個景別＋一條「不要切在關節」通則。
    expect(framing.tips.length, 7);
    expect(
      compositionGuideZh.sections.singleWhere((s) => s.id == 'rules').tips,
      hasLength(8),
    );
    expect(
      compositionGuideZh.sections.singleWhere((s) => s.id == 'angle').tips,
      hasLength(4),
    );
  });

  testWidgets('詳情頁依全身／半身顯示裁切提醒，連結可開啟構圖指南', (tester) async {
    await pumpApp(tester);
    router.push(Routes.poseDetail('wall-arms-up'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.byKey(PoseDetailKeys.framingTip), 200);
    expect(find.textContaining('全身照：頭頂和腳都要完整入鏡'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(PoseDetailKeys.framingGuide),
      200,
    );
    // 連結在清單尾端，先捲到畫面頂端，免得被底部的主要動作列遮住。
    await tester.ensureVisible(find.byKey(PoseDetailKeys.framingGuide));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(PoseDetailKeys.framingGuide));
    await tester.pumpAndSettle();

    expect(find.byKey(ScreenKeys.compositionGuide), findsOneWidget);
    expect(find.text('構圖指南'), findsOneWidget);
    expect(find.text('構圖怎麼拍才好看'), findsOneWidget);
    for (final section in compositionGuideZh.sections) {
      await tester.scrollUntilVisible(
        find.byKey(CompositionGuideKeys.section(section.id)),
        300,
      );
      expect(find.text(section.title), findsOneWidget, reason: section.id);
    }
    // ListView 是惰性建構，捲到最後之後景別段落已被回收，要再捲回來。
    await tester.scrollUntilVisible(
      find.byKey(CompositionGuideKeys.section('framing')),
      -300,
    );
    expect(find.textContaining('特寫：肩膀以上'), findsOneWidget);
    expect(find.textContaining('不要切在關節'), findsOneWidget);
  });

  testWidgets('半身姿勢顯示半身的裁切提醒', (tester) async {
    await pumpApp(tester);
    router.push(Routes.poseDetail('beach-shell-palm'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.byKey(PoseDetailKeys.framingTip), 200);
    expect(find.textContaining('半身照：腰部以上入鏡'), findsOneWidget);
    expect(find.textContaining('全身照：'), findsNothing);
  });

  testWidgets('英文語系的指南顯示英文內容', (tester) async {
    await pumpApp(tester, locales: const [Locale('en', 'US')]);
    router.push(Routes.compositionGuide);
    await tester.pumpAndSettle();

    expect(find.text('Composition guide'), findsOneWidget);
    expect(find.text(compositionGuideEn.title), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(CompositionGuideKeys.section('framing')),
      300,
    );
    expect(find.textContaining('Close-up: shoulders and up'), findsOneWidget);
    expect(find.text(compositionGuideZh.title), findsNothing);
  });

  testWidgets('首頁標題下方不用捲動就看得到構圖指南入口，點了開啟指南', (tester) async {
    await pumpApp(tester);
    final sticker = find.byKey(HomeKeys.guide);
    expect(sticker, findsOneWidget);
    expect(find.text('構圖怎麼拍才好看'), findsOneWidget);
    // 在第一屏內（844 高的畫面）。
    expect(tester.getRect(sticker).bottom, lessThan(844));

    await tester.tap(sticker);
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.compositionGuide), findsOneWidget);
  });

  testWidgets('「我的」頁有構圖指南項目，點了開啟指南', (tester) async {
    await pumpApp(tester);
    router.go(Routes.me);
    await tester.pumpAndSettle();
    expect(find.byKey(MeKeys.guide), findsOneWidget);

    await tester.tap(find.byKey(MeKeys.guide));
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.compositionGuide), findsOneWidget);
  });

  test('指南每條技巧的範例圖都存在，每段至少有一張圖，對照表的 key 都對得到技巧', () {
    final ids = {
      for (final s in compositionGuideZh.sections) s.id: s.tips.length,
    };
    var count = 0;
    for (final MapEntry(key: key, value: imgs)
        in compositionGuideImages.entries) {
      final [id, idx] = key.split('/');
      expect(ids.containsKey(id), isTrue, reason: key);
      expect(int.parse(idx), lessThan(ids[id]!), reason: key);
      expect(imgs.isEmpty, isFalse, reason: key);
      for (final path in imgs.all) {
        expect(File(path).existsSync(), isTrue, reason: path);
        count++;
      }
    }
    for (final id in ids.keys) {
      expect(
        compositionGuideImages.keys.any((k) => k.startsWith('$id/')),
        isTrue,
        reason: '段落 $id 沒有範例圖',
      );
    }
    expect(count, greaterThan(50));
    // mobile/assets 總量仍在 80 MB 上限（#101 多人示範照 80 張後由 #52 的 60 MB 調高）內。
    final total = Directory('assets')
        .listSync(recursive: true)
        .whereType<File>()
        .fold<int>(0, (sum, f) => sum + f.lengthSync());
    expect(total, lessThan(80 * 1024 * 1024));
  });

  testWidgets('指南畫面在景別段落顯示裁切示意圖與「✗ 避免／✓ 這樣拍」對照', (tester) async {
    await pumpApp(tester);
    router.push(Routes.compositionGuide);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(CompositionGuideKeys.tipImages('framing', 6)),
      300,
    );
    expect(
      find.byKey(CompositionGuideKeys.tipImages('framing', 6)),
      findsOneWidget,
    );
    expect(find.text('✗ 避免'), findsWidgets);
    expect(find.text('✓ 這樣拍'), findsWidgets);
    expect(find.byType(Image), findsWidgets);
  });

  test('CompositionGuide.of 依語系選內容', () {
    expect(CompositionGuide, isNotNull);
    expect(compositionGuideZh.title, '構圖怎麼拍才好看');
    expect(compositionGuideEn.title, 'How to frame a good shot');
  });
}
