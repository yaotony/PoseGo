import 'dart:convert';

import 'package:flutter/services.dart';

import 'pose_reference.dart';

/// 讀取打包在 App 裡的參考姿勢（`assets/poses/references/<slug>.json`）。
///
/// 沒有檔案或格式不對時回傳 null：該姿勢拍攝時只畫骨架、不出提示，拍照不受影響。
class PoseReferenceRepository {
  PoseReferenceRepository(this._bundle);

  final AssetBundle _bundle;
  final Map<String, Future<PoseReference?>> _cache = {};

  static String assetPath(String slug) => 'assets/poses/references/$slug.json';

  Future<PoseReference?> load(String slug) =>
      _cache.putIfAbsent(slug, () => _load(slug));

  Future<PoseReference?> _load(String slug) async {
    final String text;
    try {
      text = await _bundle.loadString(assetPath(slug), cache: false);
    } catch (_) {
      return null;
    }
    try {
      final json = jsonDecode(text);
      if (json is! Map) return null;
      final reference = PoseReference.fromJson(json.cast<String, Object?>());
      return reference.slug == slug ? reference : null;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }
}
