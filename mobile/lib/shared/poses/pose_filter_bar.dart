import 'package:flutter/material.dart';

import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../l10n/app_localizations.dart';
import 'pose.dart';
import 'pose_filter.dart';

/// 篩選列的類別與選取時的填色。
///
/// 依 DESIGN.md「狀態色」：紅色只給主要動作、黃色只給現在這一步，所以篩選 chip
/// 不用紅、黃。人數（含性別）＝葡萄紫、場景＝薄荷、難度＝珊瑚；風格、相機角度接在後面
/// 輪流沿用葡萄紫、薄荷（相鄰兩列顏色不同）；未選取一律白色貼紙。
enum PoseFilterRow {
  people(StickerTone.grape),
  scene(StickerTone.mint),
  difficulty(StickerTone.coral),
  style(StickerTone.grape),
  cameraAngle(StickerTone.mint);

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
  Key style(PoseStyle? value) =>
      Key('$prefix.filter.style.${value?.name ?? 'all'}');
  Key cameraAngle(CameraAngle? value) =>
      Key('$prefix.filter.angle.${value?.name ?? 'all'}');
  Key get search => Key('$prefix.search');
  Key get searchClear => Key('$prefix.search.clear');
}

/// 首頁與圖鑑頂部的篩選列：每一類一列、可橫向捲動、單選（第一顆是「全部」）。
///
/// 狀態來自 [PoseFilterScope]，所以首頁與圖鑑看到的是同一份篩選。
class PoseFilterBar extends StatelessWidget {
  const PoseFilterBar({
    super.key,
    required this.keys,
    this.showDifficulty = true,
    this.showSearchAndExtras = false,
  });

  final PoseFilterKeys keys;

  /// 首頁不顯示難度列。
  final bool showDifficulty;

  /// 圖鑑才有：搜尋框，以及風格、相機角度兩列。
  final bool showSearchAndExtras;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = PoseFilterScope.of(context);
    final filter = controller.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showSearchAndExtras) PoseSearchField(keys: keys),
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
        if (showSearchAndExtras) ...[
          const SizedBox(height: PoseGoSpace.xs),
          _ChipRow(
            key: keys.row(PoseFilterRow.style),
            label: l10n.filterStyleLabel,
            children: [
              for (final value in <PoseStyle?>[null, ...PoseStyle.values])
                StickerFilterChip(
                  key: keys.style(value),
                  label: value?.label(l10n) ?? l10n.filterAllStyles,
                  selectedTone: PoseFilterRow.style.selectedTone,
                  selected: filter.style == value,
                  onSelected: (_) => controller.setStyle(value),
                ),
            ],
          ),
          const SizedBox(height: PoseGoSpace.xs),
          _ChipRow(
            key: keys.row(PoseFilterRow.cameraAngle),
            label: l10n.filterAngleLabel,
            children: [
              for (final value in <CameraAngle?>[null, ...CameraAngle.values])
                StickerFilterChip(
                  key: keys.cameraAngle(value),
                  label: value?.label(l10n) ?? l10n.filterAllAngles,
                  selectedTone: PoseFilterRow.cameraAngle.selectedTone,
                  selected: filter.cameraAngle == value,
                  onSelected: (_) => controller.setCameraAngle(value),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// 圖鑑的關鍵字搜尋框：輸入即過濾，清除鈕或「清除篩選」會一併清掉文字。
class PoseSearchField extends StatefulWidget {
  const PoseSearchField({super.key, required this.keys});

  final PoseFilterKeys keys;

  @override
  State<PoseSearchField> createState() => _PoseSearchFieldState();
}

class _PoseSearchFieldState extends State<PoseSearchField> {
  final _text = TextEditingController();
  PoseFilterController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = PoseFilterScope.of(context);
    if (!identical(next, _controller)) {
      _controller?.removeListener(_sync);
      _controller = next..addListener(_sync);
      _text.text = next.value.query;
    }
  }

  /// 篩選被外部清除時（例如空狀態的「清除篩選」），輸入框跟著清空。
  void _sync() {
    final query = _controller!.value.query;
    if (_text.text != query) _text.text = query;
  }

  @override
  void dispose() {
    _controller?.removeListener(_sync);
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        PoseGoSpace.gutter,
        PoseGoSpace.xs,
        PoseGoSpace.gutter,
        PoseGoSpace.xs,
      ),
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _text,
        builder: (context, value, _) => TextField(
          key: widget.keys.search,
          controller: _text,
          textInputAction: TextInputAction.search,
          onChanged: (text) => _controller!.setQuery(text),
          decoration: InputDecoration(
            hintText: l10n.gallerySearchHint,
            prefixIcon: const Icon(Icons.search),
            suffixIcon: value.text.isEmpty
                ? null
                : IconButton(
                    key: widget.keys.searchClear,
                    tooltip: l10n.gallerySearchClear,
                    icon: const Icon(Icons.close),
                    onPressed: () => _controller!.setQuery(''),
                  ),
          ),
        ),
      ),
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
