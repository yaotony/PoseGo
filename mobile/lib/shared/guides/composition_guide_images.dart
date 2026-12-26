/// 構圖指南每條技巧的範例圖（#77）。
///
/// 以「段落 id/技巧序號」查表，中英文共用同一組圖，所以不放在各語系的內容檔。
/// 圖片由 `assets/guide/tool/build_guide_images.py` 從示範照產生，放在 `mobile/assets/guide/`。
class GuideImages {
  const GuideImages({this.images = const [], this.pairs = const []});

  /// 直接示範的圖，最多兩張並排。
  final List<String> images;

  /// 「✗ 避免／✓ 這樣拍」對照，每組兩張並排。
  final List<GuidePair> pairs;

  bool get isEmpty => images.isEmpty && pairs.isEmpty;

  /// 這條技巧用到的所有圖片路徑。
  List<String> get all => [
    ...images,
    for (final p in pairs) ...[p.bad, p.good],
  ];
}

class GuidePair {
  const GuidePair(this.bad, this.good);

  final String bad;
  final String good;
}

String _g(String name) => 'assets/guide/$name.jpg';

GuidePair _pair(String bad, String good) => GuidePair(_g(bad), _g(good));

/// 重產前後的對照（#68、#73）。
GuidePair _fix(String slug) => GuidePair(_g('before-$slug'), _g('after-$slug'));

/// key 為 `<段落 id>/<技巧序號>`。
final Map<String, GuideImages> compositionGuideImages = {
  'subject/0': GuideImages(images: [_g('subject-person'), _g('subject-scene')]),
  'subject/1': GuideImages(images: [_g('thirds-grid')]),
  'framing/0': GuideImages(images: [_g('shot-closeup')]),
  'framing/1': GuideImages(images: [_g('shot-half')]),
  'framing/2': GuideImages(images: [_g('shot-three-quarter')]),
  'framing/3': GuideImages(images: [_g('shot-nine-tenths')]),
  'framing/4': GuideImages(images: [_g('shot-full')]),
  'framing/5': GuideImages(images: [_g('shot-environment')]),
  'framing/6': GuideImages(
    pairs: [
      _pair('cut-knee-bad', 'cut-thigh-good'),
      _pair('cut-ankle-bad', 'cut-calf-good'),
    ],
  ),
  'rules/0': GuideImages(images: [_g('thirds-grid'), _g('horizon-third')]),
  'rules/1': GuideImages(
    images: [_g('horizon-third')],
    pairs: [_fix('beach-shell-palm')],
  ),
  'rules/2': GuideImages(images: [_g('foreground'), _g('foreground-2')]),
  'rules/3': GuideImages(
    images: [_g('lines-symmetry'), _g('lines-symmetry-2')],
  ),
  'rules/4': GuideImages(images: [_g('frame-arch'), _g('frame-garden')]),
  'rules/5': GuideImages(images: [_g('center'), _g('center-2')]),
  'rules/6': GuideImages(images: [_g('leading-steps'), _g('leading-trail')]),
  'rules/7': GuideImages(images: [_g('scale-big'), _g('scale-big-2')]),
  'angle/0': GuideImages(images: [_g('angle-low'), _g('angle-low-2')]),
  'angle/1': GuideImages(images: [_g('angle-eye')]),
  'angle/2': GuideImages(images: [_g('angle-high'), _g('angle-high-2')]),
  'angle/3': GuideImages(pairs: [_fix('mountain-peak-jump')]),
  'color/0': GuideImages(images: [_g('color-contrast')]),
  'color/1': GuideImages(images: [_g('color-complement')]),
  'color/2': GuideImages(images: [_g('color-same')]),
  'color/3': GuideImages(images: [_g('color-calm')]),
  'mistakes/0': GuideImages(
    pairs: [
      _fix('garden-flower-crown'),
      _fix('beach-sunglasses-up'),
      _fix('cafe-sketchbook'),
    ],
  ),
  'mistakes/1': GuideImages(
    pairs: [
      _fix('cafe-balcony-rail'),
      _fix('beach-palm-lean'),
      _fix('other-maple-lean'),
    ],
  ),
  'mistakes/2': GuideImages(
    pairs: [_fix('beach-sit-knees'), _fix('beach-kneel-sunset')],
  ),
  'mistakes/3': GuideImages(
    pairs: [_fix('mountain-peak-jump'), _fix('other-haystack')],
  ),
  'orientation/0': GuideImages(images: [_g('orient-portrait')]),
};

/// 取得某段落某條技巧的圖；沒有就回傳空的。
GuideImages guideImagesFor(String sectionId, int tipIndex) =>
    compositionGuideImages['$sectionId/$tipIndex'] ?? const GuideImages();
