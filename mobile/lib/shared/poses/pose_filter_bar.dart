import 'package:flutter/material.dart';

import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../l10n/app_localizations.dart';
import 'pose.dart';
import 'pose_filter.dart';

/// 篩選列的類別與選取時的填色。
///
/// 依 DESIGN.md「狀態色」：紅色只給主要動作、黃色只給現在這一步，所以篩選 chip
/// 不用紅、黃。人數（含性別）＝葡萄紫、場景＝薄荷、難度＝珊瑚；未選取一律白色貼紙。
enum PoseFilterRow {
  people(StickerTone.grape),
  scene(StickerTone.mint),
  difficulty(StickerTone.coral);

  const PoseFilterRow(this.selectedTone);

  final StickerTone selectedTone;
}

/// 篩選 chip 的 key，測試用。[prefix] 區分首頁與圖鑑。
class PoseFilterKeys {
  const PoseFilterKeys(this.prefix);

  final String prefix;

  Key row(PoseFilterRow row) => Key('$prefix.filters.${row.name}');
  Key people(PeopleFilter? value) =>
      Key('$prefix.filter.people.${value?.name ?? 'all'}');
  Key scene(PoseScene? value) =>
      Key('$prefix.filter.scene.${value?.name ?? 'all'}');
  Key difficulty(PoseDifficulty? value) =>
      Key('$prefix.filter.difficulty.${value?.name ?? 'all'}');
}

/// 首頁與圖鑑頂部的篩選列：每一類一列、可橫向捲動、單選（第一顆是「全部」）。
///
/// 狀態來自 [PoseFilterScope]，所以首頁與圖鑑看到的是同一份篩選。
class PoseFilterBar extends StatelessWidget {
  const PoseFilterBar({
    super.key,
    required this.keys,
    this.showDifficulty = true,
  });

  final PoseFilterKeys keys;

  /// 首頁不顯示難度列。
  final bool showDifficulty;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = PoseFilterScope.of(context);
    final filter = controller.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ChipRow(
          key: keys.row(PoseFilterRow.people),
          label: l10n.filterPeopleLabel,
          children: [
            for (final value in <PeopleFilter?>[null, ...PeopleFilter.values])
              StickerFilterChip(
                key: keys.people(value),
                label: value?.label(l10n) ?? l10n.filterAllPeople,
                selectedTone: PoseFilterRow.people.selectedTone,
                selected: filter.people == value,
                onSelected: (_) => controller.setPeople(value),
              ),
          ],
        ),
        const SizedBox(height: PoseGoSpace.xs),
        _ChipRow(
          key: keys.row(PoseFilterRow.scene),
          label: l10n.filterSceneLabel,
          children: [
            for (final value in <PoseScene?>[null, ...PoseScene.values])
              StickerFilterChip(
                key: keys.scene(value),
                label: value?.label(l10n) ?? l10n.filterAllScenes,
                selectedTone: PoseFilterRow.scene.selectedTone,
                selected: filter.scene == value,
                onSelected: (_) => controller.setScene(value),
              ),
          ],
        ),
        if (showDifficulty) ...[
          const SizedBox(height: PoseGoSpace.xs),
          _ChipRow(
            key: keys.row(PoseFilterRow.difficulty),
            label: l10n.filterDifficultyLabel,
            children: [
              for (final value in <PoseDifficulty?>[
                null,
                ...PoseDifficulty.values,
              ])
                StickerFilterChip(
                  key: keys.difficulty(value),
                  label: value?.label(l10n) ?? l10n.filterAllDifficulty,
                  selectedTone: PoseFilterRow.difficulty.selectedTone,
                  selected: filter.difficulty == value,
                  onSelected: (_) => controller.setDifficulty(value),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// 一列可橫向捲動的 chip。上下各留 4px，chip 的硬邊厚度陰影才不會被裁掉。
class _ChipRow extends StatelessWidget {
  const _ChipRow({super.key, required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: label,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(
          PoseGoSpace.gutter,
          PoseGoSpace.xs,
          PoseGoSpace.gutter,
          PoseGoSpace.xs,
        ),
        child: Row(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: PoseGoSpace.sm),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// 貼紙材質的篩選 chip：標準 [FilterChip]，外加硬邊下移的厚度陰影。
class StickerFilterChip extends StatelessWidget {
  const StickerFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.selectedTone,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final StickerTone selectedTone;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tone = selected ? selectedTone : StickerTone.white;
    final labelStyle = Theme.of(context).chipTheme.labelStyle
        ?.copyWith(color: tone.foreground(p));
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(PoseGoRadius.chip),
        boxShadow: PoseGoShadow.chip(p.ink),
      ),
      child: FilterChip(
        label: Text(label),
        labelStyle: labelStyle,
        selected: selected,
        selectedColor: selectedTone.fill(p),
        onSelected: onSelected,
        // 不外擴觸控區：外擴的透明區會讓厚度陰影變成一大塊方框。
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}
