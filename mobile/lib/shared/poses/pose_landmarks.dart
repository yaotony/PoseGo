import 'dart:convert';

import 'package:flutter/services.dart';

/// 身體部位，對應詳情頁「身體怎麼擺」的五段文字。
enum BodyPart { head, shoulders, hands, waist, legs }

/// 一張示範照的 33 個 MediaPipe BlazePose 關鍵點（正規化座標，可能略超出 0～1）。
///
/// 由 `assets/poses/tool/extract_landmarks.py` 產生到 `assets/poses/landmarks.json`（#81）。
class PoseLandmarks {
  const PoseLandmarks(this.points, this.visibility);

  final List<Offset> points;
  final List<double> visibility;

  // MediaPipe 點位索引。
  static const nose = 0;
  static const leftShoulder = 11, rightShoulder = 12;
  static const leftElbow = 13, rightElbow = 14;
  static const leftWrist = 15, rightWrist = 16;
  static const leftHip = 23, rightHip = 24;
  static const leftKnee = 25, rightKnee = 26;
  static const leftAnkle = 27, rightAnkle = 28;

  /// 骨架連線（MediaPipe 標準連法，去掉臉部細節）。
  static const connections = <(int, int)>[
    (11, 12),
    (11, 13),
    (13, 15),
    (12, 14),
    (14, 16),
    (11, 23),
    (12, 24),
    (23, 24),
    (23, 25),
    (25, 27),
    (24, 26),
    (26, 28),
    (27, 29),
    (29, 31),
    (28, 30),
    (30, 32),
    (15, 17),
    (15, 19),
    (16, 18),
    (16, 20),
  ];

  static const _partIndices = <BodyPart, List<int>>{
    BodyPart.head: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
    BodyPart.shoulders: [11, 12, 13, 14],
    BodyPart.hands: [15, 16, 17, 18, 19, 20, 21, 22],
    BodyPart.waist: [11, 12, 23, 24],
    BodyPart.legs: [23, 24, 25, 26, 27, 28, 29, 30, 31, 32],
  };

  /// 某部位在畫面上的正規化區域（已外擴、限制在畫面內）。
  /// 可見度太低的點不算；全部不可見時回傳 null。
  Rect? regionOf(BodyPart part) {
    final idx = _partIndices[part]!.where((i) => visibility[i] >= 0.3).toList();
    if (idx.isEmpty) return null;
    var left = 1.0, top = 1.0, right = 0.0, bottom = 0.0;
    for (final i in idx) {
      final p = points[i];
      left = p.dx < left ? p.dx : left;
      right = p.dx > right ? p.dx : right;
      top = p.dy < top ? p.dy : top;
      bottom = p.dy > bottom ? p.dy : bottom;
    }
    // 肩與腰只取關鍵點之間的帶狀區域，不要含整個手臂。
    if (part == BodyPart.shoulders) {
      bottom = top + (bottom - top) * 0.5;
    } else if (part == BodyPart.waist) {
      top = top + (bottom - top) * 0.55;
    }
    final w = right - left, h = bottom - top;
    final size = (w > h ? w : h) * 1.6 + 0.12;
    final cx = (left + right) / 2, cy = (top + bottom) / 2;
    return Rect.fromCenter(
      center: Offset(cx, cy),
      width: size,
      height: size,
    ).intersect(const Rect.fromLTWH(0, 0, 1, 1));
  }

  /// 腳底最低點的 y（正規化），沒有可見的腳回傳 null。
  double? get feetBottom {
    final ys = [
      27,
      28,
      29,
      30,
      31,
      32,
    ].where((i) => visibility[i] >= 0.3).map((i) => points[i].dy).toList();
    if (ys.isEmpty) return null;
    return ys.reduce((a, b) => a > b ? a : b);
  }

  /// 髖部中點 y；大腿中段 = 髖到膝的一半。
  double? get hipY => _midY(leftHip, rightHip);
  double? get kneeY => _midY(leftKnee, rightKnee);

  double? _midY(int a, int b) {
    final ok = [a, b].where((i) => visibility[i] >= 0.3).toList();
    if (ok.isEmpty) return null;
    return ok.map((i) => points[i].dy).reduce((x, y) => x + y) / ok.length;
  }

  static PoseLandmarks fromJson(List<dynamic> raw) => PoseLandmarks(
    [
      for (final p in raw)
        Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()),
    ],
    [for (final p in raw) (p[2] as num).toDouble()],
  );
}

/// 讀取並快取 landmarks.json。測試與 App 共用同一份資產。
class PoseLandmarksStore {
  PoseLandmarksStore({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static const assetPath = 'assets/poses/landmarks.json';

  final AssetBundle _bundle;
  Future<Map<String, PoseLandmarks>>? _loading;
  Map<String, PoseLandmarks>? _all;

  Future<Map<String, PoseLandmarks>> load() => _loading ??= _bundle
      .loadString(assetPath)
      .then(
        (text) => {
          for (final MapEntry(key: slug, value: raw)
              in (jsonDecode(text) as Map<String, dynamic>).entries)
            slug: PoseLandmarks.fromJson(raw as List<dynamic>),
        },
      )
      .catchError((Object _) => <String, PoseLandmarks>{})
      .then((all) => _all = all);

  /// 載入完成後可同步取得；還沒載好回傳 null。FutureBuilder 用它當 initialData，
  /// 第二次進同一個姿勢不會閃一下退回畫面。
  PoseLandmarks? cachedOf(String slug) => _all?[slug];

  final _bySlug = <String, Future<PoseLandmarks?>>{};

  /// 同一個 slug 永遠回傳同一個 Future 實例，FutureBuilder 重建時不會閃回載入中。
  Future<PoseLandmarks?> of(String slug) =>
      _bySlug[slug] ??= load().then((all) => all[slug]);
}
