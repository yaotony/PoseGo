import 'package:flutter/material.dart';

import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../l10n/app_localizations.dart';

/// 首頁的篩選條件。
///
/// 選取時的填色依類別固定：人數＝黃、場景＝紅、風格＝薄荷（草稿 B 的配色），
/// 其他條件（難度、腳架友善）選取時用葡萄紫；未選取一律是白色貼紙。
enum HomeFilter {
  onePerson(StickerTone.yellow),
  beach(StickerTone.red),
  natural(StickerTone.mint),
  beginner(StickerTone.grape),
  tripodFriendly(StickerTone.grape);

  const HomeFilter(this.selectedTone);

  final StickerTone selectedTone;

  /// 首頁預設選取的條件（草稿 B：1 人、海邊、自然）。
  static const initialSelection = {onePerson, beach, natural};

  String label(AppLocalizations l10n) => switch (this) {
    HomeFilter.onePerson => l10n.filterOnePerson,
    HomeFilter.beach => l10n.filterBeach,
    HomeFilter.natural => l10n.filterNatural,
    HomeFilter.beginner => l10n.filterBeginner,
    HomeFilter.tripodFriendly => l10n.filterTripodFriendly,
  };
}

/// 貼紙材質的篩選 chip：標準 [FilterChip]，外加硬邊下移的厚度陰影。
class HomeFilterChip extends StatelessWidget {
  const HomeFilterChip({
    super.key,
    required this.filter,
    required this.selected,
    required this.onSelected,
  });

  final HomeFilter filter;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l10n = AppLocalizations.of(context);
    final tone = selected ? filter.selectedTone : StickerTone.white;
    final labelStyle = Theme.of(context).chipTheme.labelStyle
        ?.copyWith(color: tone.foreground(p));
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(PoseGoRadius.chip),
        boxShadow: PoseGoShadow.chip(p.ink),
      ),
      child: FilterChip(
        label: Text(filter.label(l10n)),
        labelStyle: labelStyle,
        selected: selected,
        selectedColor: filter.selectedTone.fill(p),
        onSelected: onSelected,
        // 不外擴觸控區：外擴的透明區會讓厚度陰影變成一大塊方框。
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}
