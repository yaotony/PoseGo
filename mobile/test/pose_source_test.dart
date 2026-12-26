import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:posego/shared/poses/pose_catalog.dart';
import 'package:posego/shared/poses/pose_source.dart';

import 'helpers/fake_pose_api.dart';

void main() {
  test('預設讀本機 catalog，沒有載入中也沒有提示，也不打 API', () {
    final api = FakePoseApiClient();
    final source = PoseSourceController(api: api);
    addTearDown(source.dispose);

    expect(source.mode, PoseSourceMode.local);
    expect(source.poses, same(PoseCatalog.all));
    expect(source.isLoading, isFalse);
    expect(source.notice, PoseSourceNotice.none);
    expect(api.listCalls, 0);
  });

  test('切到 API：載入中 → 換成 API 姿勢；切回本機立刻還原', () async {
    final api = FakePoseApiClient()..listGate = Completer<void>();
    final source = PoseSourceController(api: api);
    addTearDown(source.dispose);

    final switching = source.setMode(PoseSourceMode.api);
    expect(source.isLoading, isTrue);
    expect(source.poses, same(PoseCatalog.all), reason: '載入期間先保留本機清單');

    api.listGate!.complete();
    await switching;

    expect(source.isLoading, isFalse);
    expect(source.notice, PoseSourceNotice.none);
    expect(source.poses, hasLength(PoseCatalog.all.length));
    expect(source.poses.every((p) => p.remoteId != null), isTrue);
    expect(source.byId('beach-look-back')!.copy!.name, startsWith('雲端'));

    await source.setMode(PoseSourceMode.local);
    expect(source.poses, same(PoseCatalog.all));
  });

  test('列表取不到：退回本機 catalog 並提示，重試成功後恢復', () async {
    final api = FakePoseApiClient(failList: true);
    final source = PoseSourceController(api: api);
    addTearDown(source.dispose);

    await source.setMode(PoseSourceMode.api);
    expect(source.mode, PoseSourceMode.api, reason: '使用者選的來源不因失敗而改變');
    expect(source.isFallback, isTrue);
    expect(source.notice, PoseSourceNotice.listFallback);
    expect(source.poses, same(PoseCatalog.all));

    source.dismissNotice();
    expect(source.notice, PoseSourceNotice.none);

    api.failList = false;
    await source.reload();
    expect(source.notice, PoseSourceNotice.none);
    expect(source.poses.first.remoteId, isNotNull);
  });

  test('沒有設定 API client 時，切到 API 等同斷線：退回本機並提示', () async {
    final source = PoseSourceController();
    addTearDown(source.dispose);
    await source.setMode(PoseSourceMode.api);
    expect(source.notice, PoseSourceNotice.listFallback);
    expect(source.poses, same(PoseCatalog.all));
  });

  test('切回本機後，先前進行中的 API 請求結果會被丟掉', () async {
    final api = FakePoseApiClient()..listGate = Completer<void>();
    final source = PoseSourceController(api: api);
    addTearDown(source.dispose);

    final switching = source.setMode(PoseSourceMode.api);
    await source.setMode(PoseSourceMode.local);
    api.listGate!.complete();
    await switching;

    expect(source.mode, PoseSourceMode.local);
    expect(source.poses, same(PoseCatalog.all));
    expect(source.isLoading, isFalse);
  });

  test('詳情：API 模式請求一次並快取；失敗時退回本機內容並提示', () async {
    final api = FakePoseApiClient();
    final source = PoseSourceController(api: api);
    addTearDown(source.dispose);
    await source.setMode(PoseSourceMode.api);
    final summary = source.byId('beach-sit-knees')!;

    final first = await source.detail(summary);
    final second = await source.detail(summary);
    expect(first.copy!.body.head, cloudHeadText);
    expect(identical(first, second), isTrue);
    expect(api.detailCalls, 1);

    final other = source.byId('cafe-hair-tuck')!;
    api.failDetail = true;
    final fallback = await source.detail(other);
    expect(fallback, same(PoseCatalog.byId('cafe-hair-tuck')));
    expect(fallback.copy, isNull, reason: '本機姿勢的文案走本機文案表');
    expect(source.notice, PoseSourceNotice.detailFallback);
  });

  test('詳情：本機模式直接回傳，不打 API', () async {
    final api = FakePoseApiClient();
    final source = PoseSourceController(api: api);
    addTearDown(source.dispose);
    final pose = PoseCatalog.byId('beach-sit-knees')!;
    expect(await source.detail(pose), same(pose));
    expect(api.detailCalls, 0);
  });
}
