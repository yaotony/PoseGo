import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:posego/core/api/pose_api_client.dart';
import 'package:posego/shared/poses/pose.dart';
import 'package:posego/shared/poses/pose_catalog.dart';

import 'helpers/fake_pose_api.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  group('HttpPoseApiClient.fetchPoses', () {
    test('帶 limit／offset 逐頁取完並依本機 catalog 順序排列', () async {
      final all = PoseCatalog.all.reversed.toList(); // 故意反過來，驗證排序
      final requested = <Map<String, String>>[];
      final client = HttpPoseApiClient(
        baseUrl: 'http://api.test/api/v1/',
        pageSize: 10,
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/poses');
          requested.add(request.url.queryParameters);
          final limit = int.parse(request.url.queryParameters['limit']!);
          final offset = int.parse(request.url.queryParameters['offset']!);
          return _json({
            'items': [
              for (final p in all.skip(offset).take(limit)) cloudSummaryJson(p),
            ],
            'total': all.length,
            'limit': limit,
            'offset': offset,
          });
        }),
      );

      final poses = await client.fetchPoses();

      expect(requested.map((q) => q['offset']), [
        for (var offset = 0; offset < all.length; offset += 10) '$offset',
      ]);
      expect(poses.map((p) => p.slug), PoseCatalog.all.map((p) => p.slug));
      final first = poses.first;
      expect(first.remoteId, isNotNull);
      expect(first.copy!.name, '$cloudNamePrefix${first.slug}');
      expect(first.scene, PoseCatalog.all.first.scene);
      expect(first.gender, PoseCatalog.all.first.gender);
    });

    test('API 的 intermediate 對應 App 的 mid，未知場景歸到其他', () async {
      final json = cloudSummaryJson(PoseCatalog.all.first)
        ..['difficulty'] = 'intermediate'
        ..['scene'] = 'space-station'
        ..['gender'] = 'any'
        ..['framing'] = 'half';
      final pose = PoseApiMapper.summary(json, 0);
      expect(pose.difficulty, PoseDifficulty.mid);
      expect(pose.scene, PoseScene.other);
      expect(pose.gender, PoseGender.any);
      expect(pose.framing, PoseFraming.half);
    });

    test('本機 catalog 沒有的姿勢也能映射，填色依順序輪流', () {
      final json = cloudSummaryJson(PoseCatalog.all.first)
        ..['slug'] = 'brand-new-pose';
      final pose = PoseApiMapper.summary(json, 5);
      expect(pose.slug, 'brand-new-pose');
      expect(PoseCatalog.byId('brand-new-pose'), isNull);
      expect(pose.tone, isNotNull);
    });

    test('風格取第一個認得的；本機沒有的姿勢相機角度先當平視，詳情再補', () {
      final json = cloudSummaryJson(PoseCatalog.all.first)
        ..['slug'] = 'brand-new-pose'
        ..['styles'] = ['unknown-style', 'playful', 'romantic'];
      final pose = PoseApiMapper.summary(json, 0);
      expect(pose.style, PoseStyle.playful);
      expect(pose.cameraAngle, CameraAngle.eyeLevel);

      final detailed = PoseApiMapper.detail({
        ...json,
        'camera_angle': 'high',
        'body_instructions': {},
      }, pose);
      expect(detailed.cameraAngle, CameraAngle.highAngle);
      expect(detailed.style, PoseStyle.playful);
    });

    test('本機 catalog 有的姿勢沿用本機的風格與相機角度', () {
      final local = PoseCatalog.byId('beach-look-back')!;
      final json = cloudSummaryJson(local)..['styles'] = ['playful'];
      final pose = PoseApiMapper.summary(json, 0);
      expect(pose.style, local.style);
      expect(pose.cameraAngle, local.cameraAngle);
    });

    test('非 200 回應丟 PoseApiException', () async {
      final client = HttpPoseApiClient(
        client: MockClient((_) async => _json({'error': 'x'}, 500)),
      );
      await expectLater(client.fetchPoses(), throwsA(isA<PoseApiException>()));
    });

    test('斷線（ClientException）丟 PoseApiException', () async {
      final client = HttpPoseApiClient(
        client: MockClient((_) async => throw http.ClientException('offline')),
      );
      await expectLater(client.fetchPoses(), throwsA(isA<PoseApiException>()));
    });

    test('逾時丟 PoseApiException', () async {
      final client = HttpPoseApiClient(
        timeout: const Duration(milliseconds: 20),
        client: MockClient((_) => Completer<http.Response>().future),
      );
      await expectLater(client.fetchPoses(), throwsA(isA<PoseApiException>()));
    });

    test('回應格式不符丟 PoseApiException', () async {
      for (final body in <Object>[
        {'items': 'nope', 'total': 1},
        {'total': 1},
        [1, 2, 3],
      ]) {
        final client = HttpPoseApiClient(
          client: MockClient((_) async => _json(body)),
        );
        await expectLater(
          client.fetchPoses(),
          throwsA(isA<PoseApiException>()),
          reason: '$body',
        );
      }
      final broken = HttpPoseApiClient(
        client: MockClient((_) async => http.Response('<html>', 200)),
      );
      await expectLater(broken.fetchPoses(), throwsA(isA<PoseApiException>()));
    });
  });

  group('HttpPoseApiClient.fetchDetail', () {
    test('以 remoteId 取詳情並把文案併進列表姿勢', () async {
      final local = PoseCatalog.byId('beach-look-back')!;
      final base = PoseApiMapper.summary(cloudSummaryJson(local), 0);
      late Uri requested;
      final client = HttpPoseApiClient(
        baseUrl: 'http://api.test/api/v1',
        client: MockClient((request) async {
          requested = request.url;
          return _json(cloudDetailJson(local));
        }),
      );

      final full = await client.fetchDetail(base);

      expect(requested.path, '/api/v1/poses/${base.remoteId}');
      expect(full.slug, base.slug);
      expect(full.tone, base.tone);
      expect(full.copy!.body.head, cloudHeadText);
      expect(full.copy!.camera, '雲端的相機擺位');
      expect(full.copy!.framing, '雲端的構圖提示');
      expect(full.copy!.safety, '雲端的安全注意');
    });

    test('404 丟 PoseApiException；沒有 remoteId 的本機姿勢也丟', () async {
      final local = PoseCatalog.byId('beach-look-back')!;
      final base = PoseApiMapper.summary(cloudSummaryJson(local), 0);
      final notFound = HttpPoseApiClient(
        client: MockClient((_) async => _json({'error': 'nf'}, 404)),
      );
      await expectLater(
        notFound.fetchDetail(base),
        throwsA(isA<PoseApiException>()),
      );
      await expectLater(
        notFound.fetchDetail(local),
        throwsA(isA<PoseApiException>()),
      );
    });
  });
}
