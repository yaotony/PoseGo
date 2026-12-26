import 'dart:async';

import 'package:posego/core/api/pose_api_client.dart';
import 'package:posego/shared/poses/pose.dart';
import 'package:posego/shared/poses/pose_catalog.dart';

/// 雲端文案的名稱前綴：用來證明畫面顯示的是 API 內容，而不是本機 catalog。
const cloudNamePrefix = '雲端';

/// 雲端詳情的身體部位文字（每個姿勢相同，方便斷言）。
const cloudHeadText = '雲端的頭部指示';

/// 與後端 `GET /poses` 同形狀的一筆資料，內容取自本機 catalog，名稱加上 [cloudNamePrefix]。
Map<String, dynamic> cloudSummaryJson(Pose pose) => {
  'id':
      '00000000-0000-4000-8000-${pose.slug.hashCode.abs().toString().padLeft(12, '0')}',
  'slug': pose.slug,
  'name': '$cloudNamePrefix${pose.slug}',
  'description': '說明',
  'people_min': pose.people,
  'people_max': pose.people,
  'difficulty': pose.difficulty == PoseDifficulty.beginner
      ? 'beginner'
      : 'intermediate',
  'gender': pose.gender == PoseGender.female ? 'female' : 'male',
  'framing': pose.framing.slug,
  'scene': pose.scene.slug,
  'styles': ['natural'],
  'thumbnail_url': 'placeholder://poses/${pose.slug}.jpg',
};

/// 與後端 `GET /poses/{poseId}` 同形狀的詳情。
Map<String, dynamic> cloudDetailJson(Pose pose) => {
  ...cloudSummaryJson(pose),
  'body_instructions': {
    'head': cloudHeadText,
    'shoulders': '雲端的肩膀指示',
    'hands': '雲端的手部指示',
    'waist': '雲端的腰部指示',
    'legs': '雲端的腿部指示',
    'camera': '雲端的相機擺位',
    'framing': '雲端的構圖提示',
  },
  'camera_angle': 'eye_level',
  'tripod_friendly': true,
  'safety_notes': '雲端的安全注意',
  'assets': <Object>[],
};

/// 假的 [PoseApiClient]：與本機 catalog 同樣多式的雲端內容，可設定列表／詳情失敗，或讓列表停在載入中。
class FakePoseApiClient implements PoseApiClient {
  FakePoseApiClient({this.failList = false, this.failDetail = false});

  bool failList;
  bool failDetail;

  /// 設定後，[fetchPoses] 會等這個 completer 完成才回傳（測試載入中狀態）。
  Completer<void>? listGate;

  int listCalls = 0;
  int detailCalls = 0;

  @override
  Future<List<Pose>> fetchPoses() async {
    listCalls++;
    await listGate?.future;
    if (failList) throw const PoseApiException('無法連線：假的斷線');
    return PoseApiMapper.sortLikeCatalog([
      for (var i = 0; i < PoseCatalog.all.length; i++)
        PoseApiMapper.summary(cloudSummaryJson(PoseCatalog.all[i]), i),
    ]);
  }

  @override
  Future<Pose> fetchDetail(Pose pose) async {
    detailCalls++;
    if (failDetail) throw const PoseApiException('無法連線：假的斷線');
    final local = PoseCatalog.byId(pose.slug)!;
    return PoseApiMapper.detail(cloudDetailJson(local), pose);
  }
}
