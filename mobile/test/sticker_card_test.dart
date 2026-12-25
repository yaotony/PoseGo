import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posego/app/theme/app_theme.dart';
import 'package:posego/app/theme/posego_palette.dart';
import 'package:posego/shared/widgets/sticker_card.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(body: Center(child: child)),
  );

  testWidgets('依角度旋轉、套用前景色，可點擊', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        StickerCard.tone(
          tone: StickerTone.grape,
          palette: PoseGoPalette.sticker,
          angle: 4,
          onTap: () => taps++,
          child: const Text('貼紙'),
        ),
      ),
    );

    final rotation = tester.widget<Transform>(
      find
          .ancestor(of: find.text('貼紙'), matching: find.byType(Transform))
          .first,
    );
    expect(
      rotation.transform.getRotation().entry(1, 0),
      closeTo(math.sin(4 * math.pi / 180), 1e-6),
    );

    final text = tester.widget<RichText>(
      find.descendant(of: find.text('貼紙'), matching: find.byType(RichText)),
    );
    expect(text.text.style?.color, PoseGoPalette.sticker.stickerEdge);

    await tester.tap(find.text('貼紙'));
    expect(taps, 1);
  });

  test('珊瑚與黃色貼紙用墨色字，紅與葡萄紫用白字', () {
    const p = PoseGoPalette.sticker;
    expect(StickerTone.coral.foreground(p), p.ink);
    expect(StickerTone.yellow.foreground(p), p.ink);
    expect(StickerTone.mint.foreground(p), p.ink);
    expect(StickerTone.red.foreground(p), p.stickerEdge);
    expect(StickerTone.grape.foreground(p), p.stickerEdge);
  });

  test('旋轉角超過 ±8° 會被擋下', () {
    expect(
      () => StickerCard(angle: 12, child: const SizedBox()),
      throwsAssertionError,
    );
  });
}
