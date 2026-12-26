import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../app/theme/posego_palette.dart';
import '../../shared/poses/pose.dart';
import '../../shared/poses/pose_catalog.dart';
import '../../shared/poses/pose_copy.dart';

/// 後端 API 的根網址。`flutter run --dart-define=POSEGO_API_BASE_URL=http://10.0.2.2:8000/api/v1`
/// 可覆寫（Android 模擬器要用 10.0.2.2 指到主機）。
const defaultApiBaseUrl = String.fromEnvironment(
  'POSEGO_API_BASE_URL',
  defaultValue: 'http://localhost:8000/api/v1',
);

/// API 請求失敗：斷線、逾時、非 2xx 或回應格式不符。訊息只給開發者看，不顯示在畫面上。
class PoseApiException implements Exception {
  const PoseApiException(this.message);

  final String message;

  @override
  String toString() => 'PoseApiException: $message';
}

/// 姿勢圖鑑 API 的介面（`GET /poses`、`GET /poses/{poseId}`，公開端點，不需登入）。
///
/// 畫面不直接依賴 http：測試與離線情境注入假的實作。
abstract class PoseApiClient {
  /// 取回全部已發布姿勢的摘要（內部分頁串接），順序與本機 catalog 一致。
  Future<List<Pose>> fetchPoses();

  /// 取回 [pose]（API 來源，需有 [Pose.remoteId]）的完整內容。
  Future<Pose> fetchDetail(Pose pose);
}

/// 以 `package:http` 實作的 [PoseApiClient]。
class HttpPoseApiClient implements PoseApiClient {
  HttpPoseApiClient({
    String baseUrl = defaultApiBaseUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 8),
    this.pageSize = 100,
  }) : _baseUrl = baseUrl.endsWith('/')
           ? baseUrl.substring(0, baseUrl.length - 1)
           : baseUrl,
       _client = client ?? http.Client();

  final String _baseUrl;
  final http.Client _client;
  final Duration timeout;

  /// 每頁筆數（API 上限 100）。
  final int pageSize;

  @override
  Future<List<Pose>> fetchPoses() async {
    final summaries = <Pose>[];
    var offset = 0;
    while (true) {
      final json = await _getJson(
        '/poses',
        query: {'limit': '$pageSize', 'offset': '$offset'},
      );
      final items = json['items'];
      final total = json['total'];
      if (items is! List || total is! int) {
        throw const PoseApiException('列表回應缺少 items 或 total');
      }
      for (final item in items) {
        summaries.add(PoseApiMapper.summary(_asMap(item), summaries.length));
      }
      offset += items.length;
      if (items.isEmpty || offset >= total) break;
    }
    return PoseApiMapper.sortLikeCatalog(summaries);
  }

  @override
  Future<Pose> fetchDetail(Pose pose) async {
    final id = pose.remoteId;
    if (id == null) {
      throw const PoseApiException('這個姿勢不是 API 來源，沒有 remoteId');
    }
    final json = await _getJson('/poses/$id');
    return PoseApiMapper.detail(_asMap(json), pose);
  }

  Future<Map<String, dynamic>> _getJson(
    String path, {
    Map<String, String>? query,
  }) async {
    final uri = Uri.parse('$_baseUrl$path').replace(queryParameters: query);
    final http.Response response;
    try {
      response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(timeout);
    } on TimeoutException {
      throw const PoseApiException('連線逾時');
    } on http.ClientException catch (e) {
      throw PoseApiException('無法連線：${e.message}');
    } on Exception catch (e) {
      // 斷線時 dart:io 會丟 SocketException 等 Exception。
      throw PoseApiException('無法連線：$e');
    }
    if (response.statusCode != 200) {
      throw PoseApiException('伺服器回應 ${response.statusCode}');
    }
    try {
      return _asMap(jsonDecode(utf8.decode(response.bodyBytes)));
    } on FormatException catch (e) {
      throw PoseApiException('回應不是有效的 JSON：${e.message}');
    }
  }

  static Map<String, dynamic> _asMap(Object? value) {
    if (value is Map<String, dynamic>) return value;
    throw const PoseApiException('回應格式不符：預期 JSON 物件');
  }

  void close() => _client.close();
}

/// API JSON 與 [Pose] 之間的映射（兩個來源共用同一個 [Pose] 型別）。
abstract final class PoseApiMapper {
  /// 貼紙填色 API 沒有提供：本機 catalog 有的姿勢沿用本機的，其餘依順序輪流用。
  static const _tones = [
    StickerTone.yellow,
    StickerTone.mint,
    StickerTone.grape,
    StickerTone.coral,
  ];

  /// `GET /poses` 的一筆 [PoseSummary]。[index] 只用來在本機 catalog 沒有該姿勢時挑填色。
  static Pose summary(Map<String, dynamic> json, int index) {
    final slug = _string(json, 'slug');
    final id = _string(json, 'id');
    final name = _string(json, 'name');
    return Pose(
      slug: slug,
      scene: _scene(json['scene']),
      gender: _gender(json['gender']),
      difficulty: _difficulty(json['difficulty']),
      framing: json['framing'] == 'half' ? PoseFraming.half : PoseFraming.full,
      style: PoseCatalog.byId(slug)?.style ?? _style(json['styles']),
      // 列表沒有相機角度：本機 catalog 有的沿用本機，其餘先當平視，詳情再補。
      cameraAngle: PoseCatalog.byId(slug)?.cameraAngle ?? CameraAngle.eyeLevel,
      tone: PoseCatalog.byId(slug)?.tone ?? _tones[index % _tones.length],
      people: _int(json, 'people_min'),
      remoteId: id,
      copy: PoseCopy(
        name: name,
        body: PoseBodyCopy.empty,
        camera: '',
        framing: '',
        safety: '',
      ),
    );
  }

  /// `GET /poses/{poseId}`：把完整文案併進 [base]（保留列表映射出的欄位與填色）。
  static Pose detail(Map<String, dynamic> json, Pose base) {
    final body = json['body_instructions'];
    final instructions = body is Map<String, dynamic>
        ? body
        : const <String, dynamic>{};
    String text(Object? v) => v is String ? v : '';
    return Pose(
      slug: base.slug,
      scene: base.scene,
      gender: base.gender,
      difficulty: base.difficulty,
      framing: base.framing,
      style: base.style,
      cameraAngle:
          PoseCatalog.byId(base.slug)?.cameraAngle ??
          _cameraAngle(json['camera_angle'], base.cameraAngle),
      tone: base.tone,
      people: base.people,
      remoteId: base.remoteId,
      copy: PoseCopy(
        name: _string(json, 'name'),
        body: PoseBodyCopy(
          head: text(instructions['head']),
          shoulders: text(instructions['shoulders']),
          hands: text(instructions['hands']),
          waist: text(instructions['waist']),
          legs: text(instructions['legs']),
        ),
        camera: text(instructions['camera']),
        framing: text(instructions['framing']),
        safety: text(json['safety_notes']),
      ),
    );
  }

  /// 依本機 catalog 的順序排列（圖鑑分組內的順序在兩個來源一致）；
  /// 本機沒有的姿勢排在後面，依 slug。
  static List<Pose> sortLikeCatalog(List<Pose> poses) {
    final order = {
      for (var i = 0; i < PoseCatalog.all.length; i++)
        PoseCatalog.all[i].slug: i,
    };
    final sorted = [...poses]
      ..sort((a, b) {
        final ia = order[a.slug] ?? order.length;
        final ib = order[b.slug] ?? order.length;
        return ia != ib ? ia.compareTo(ib) : a.slug.compareTo(b.slug);
      });
    return sorted;
  }

  static String _string(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is String && value.isNotEmpty) return value;
    throw PoseApiException('回應缺少字串欄位 $key');
  }

  static int _int(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is int) return value;
    throw PoseApiException('回應缺少整數欄位 $key');
  }

  /// 未知的場景歸到「其他」，App 不會因為後端新增場景而崩潰。
  static PoseScene _scene(Object? slug) => PoseScene.values.firstWhere(
    (s) => s.slug == slug,
    orElse: () => PoseScene.other,
  );

  /// API 的 `styles` 是清單；App 一式只有一個風格，取第一個認得的，沒有就當自然。
  static PoseStyle _style(Object? styles) {
    if (styles is List) {
      for (final slug in styles) {
        for (final style in PoseStyle.values) {
          if (style.slug == slug) return style;
        }
      }
    }
    return PoseStyle.natural;
  }

  static CameraAngle _cameraAngle(Object? slug, CameraAngle fallback) {
    for (final angle in CameraAngle.values) {
      if (angle.slug == slug) return angle;
    }
    return fallback;
  }

  static PoseGender _gender(Object? value) => switch (value) {
    'female' => PoseGender.female,
    'male' => PoseGender.male,
    _ => PoseGender.any,
  };

  /// API 的 intermediate／advanced 都對應到 App 的「進階」（mid）。
  static PoseDifficulty _difficulty(Object? value) =>
      value == 'beginner' ? PoseDifficulty.beginner : PoseDifficulty.mid;
}
