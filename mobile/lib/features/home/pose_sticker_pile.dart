import 'package:flutter/material.dart';

import '../../app/theme/posego_tokens.dart';
import '../../shared/poses/pose.dart';
import '../../shared/poses/pose_sticker.dart';

/// 一張貼紙在堆裡的擺法：旋轉角、在欄內的水平位置、往下錯開的距離。
class _Placement {
  const _Placement(this.angle, this.alignX, this.dropDown);

  final double angle;
  final double alignX;
  final double dropDown;
}

/// 兩欄交錯的姿勢貼紙堆。
///
/// 擺法依草稿 B（390 寬時左欄貼紙在 x≈18／30、右欄在 x≈206／214，
/// 旋轉 -5°、4°、3°、-4°），以四張為一個循環，所以更多姿勢時仍保持同樣的節奏。
class PoseStickerPile extends StatelessWidget {
  const PoseStickerPile({
    super.key,
    required this.poses,
    required this.onTap,
    this.keyFor,
    this.isLocked,
  });

  final List<Pose> poses;
  final ValueChanged<Pose> onTap;
  final Key Function(Pose pose)? keyFor;

  /// 會員閘門（#96）：回傳 true 的姿勢顯示鎖頭。
  final bool Function(Pose pose)? isLocked;

  static const _pattern = [
    _Placement(-5, -0.85, 0),
    _Placement(4, -0.25, 22),
    _Placement(3, 0, 0),
    _Placement(-4, 0.3, 18),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final column = (width - PoseGoSpace.gutter * 2) / 2;
        // 390 寬時貼紙 150 寬（草稿 B）；寬螢幕上限 200，避免照片糊掉。
        final cardWidth = (width * 0.385).clamp(120.0, 200.0);
        final rows = <Widget>[];
        for (var i = 0; i < poses.length; i += 2) {
          final cells = <Widget>[];
          for (var j = i; j < i + 2; j++) {
            final placement = _pattern[j % _pattern.length];
            cells.add(
              SizedBox(
                width: column,
                child: j < poses.length
                    ? Padding(
                        padding: EdgeInsets.only(top: placement.dropDown),
                        child: Align(
                          alignment: Alignment(placement.alignX, -1),
                          child: SizedBox(
                            width: cardWidth,
                            child: PoseSticker(
                              key: keyFor?.call(poses[j]),
                              pose: poses[j],
                              angle: placement.angle,
                              // 會員閘門（#96）：非會員看不到的姿勢顯示鎖頭。
                              locked: isLocked?.call(poses[j]) ?? false,
                              onTap: () => onTap(poses[j]),
                            ),
                          ),
                        ),
                      )
                    : null,
              ),
            );
          }
          if (rows.isNotEmpty) {
            rows.add(const SizedBox(height: PoseGoSpace.sm));
          }
          rows.add(
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: cells),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: PoseGoSpace.gutter),
          child: Column(children: rows),
        );
      },
    );
  }
}
