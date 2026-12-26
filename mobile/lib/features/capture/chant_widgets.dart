import 'package:flutter/material.dart';

import '../../app/theme/posego_tokens.dart';
import '../../core/capture/group_chant.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/poses/pose_catalog.dart';
import '../../shared/poses/pose_photo.dart';
import '../../shared/widgets/sticker_card.dart';

/// 團體口號（#102）元件的 key，測試用。
abstract final class ChantKeys {
  static const chip = Key('capture.chant.chip');
  static const sheet = Key('capture.chant.sheet');
  static const search = Key('capture.chant.search');
  static const random = Key('capture.chant.random');
  static const hint = Key('capture.chant.hint');
  static const overlay = Key('capture.chant.overlay');
  static const gestureThumb = Key('capture.chant.gestureThumb');
  static Key option(String id) => Key('capture.chant.option.$id');
}

String chantGroupLabel(AppLocalizations l10n, String tag) => switch (tag) {
  'classic' => l10n.chantGroupClassic,
  'couple' => l10n.chantGroupCouple,
  'family' => l10n.chantGroupFamily,
  'friends' => l10n.chantGroupFriends,
  'seasonal' => l10n.chantGroupSeasonal,
  'gesture' => l10n.chantGroupGesture,
  _ => tag,
};

/// 「大家一起喊：甜！」；答案是動作時改成「大家一起：比心」。
String chantAnswerLine(AppLocalizations l10n, GroupChant chant) =>
    chant.isGesture
    ? l10n.chantDoGesture(chant.answerText)
    : l10n.chantShoutAnswer(chant.answer);

/// 構圖列上方的「口號」chip：顯示目前選的口號或「隨機」，點了開選擇面板。
class ChantChipRow extends StatelessWidget {
  const ChantChipRow({super.key, required this.selected, required this.onTap});

  /// 目前選定的口號；null＝隨機。
  final GroupChant? selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      height: 40,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: PoseGoSpace.gutter),
          child: ActionChip(
            key: ChantKeys.chip,
            avatar: const Icon(Icons.campaign_outlined, size: 18),
            label: Text(
              l10n.chantChipLabel(selected?.prompt ?? l10n.chantRandom),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            onPressed: onTap,
          ),
        ),
      ),
    );
  }
}

/// 姿勢名牌下方的口號提示：「口號：西瓜甜不甜？→ 甜！」。
class ChantHint extends StatelessWidget {
  const ChantHint({super.key, required this.chant});

  /// 要顯示的口號；null＝隨機模式還沒抽。
  final GroupChant? chant;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = chant == null
        ? l10n.chantLineRandom
        : l10n.chantLine(chant!.prompt, chant!.answer);
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: PoseGoSpace.gutter),
        child: StickerCard(
          key: ChantKeys.hint,
          showEdge: false,
          elevation: StickerElevation.low,
          borderRadius: PoseGoRadius.chip,
          padding: const EdgeInsets.symmetric(
            horizontal: PoseGoSpace.md,
            vertical: PoseGoSpace.xs + 2,
          ),
          child: Text(text, style: Theme.of(context).textTheme.labelLarge),
        ),
      ),
    );
  }
}

/// 倒數大字下方的口號字幕：問句與「大家一起喊：甜！」；口號有搭配手勢（#103）時，
/// 下面再顯示該手勢的 1x 縮圖，讓大家看一眼就知道手怎麼比。
class ChantCountdownCaption extends StatelessWidget {
  const ChantCountdownCaption({super.key, required this.chant});

  final GroupChant chant;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final gesture = PoseCatalog.byId(chant.gestureId);
    return Semantics(
      liveRegion: true,
      child: StickerCard(
        key: ChantKeys.overlay,
        angle: -2,
        edgeWidth: PoseGoSticker.edgeSmall,
        borderRadius: PoseGoRadius.stickerSmall,
        elevation: StickerElevation.low,
        padding: const EdgeInsets.symmetric(
          horizontal: PoseGoSpace.lg,
          vertical: PoseGoSpace.sm,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              chant.prompt,
              textAlign: TextAlign.center,
              style: theme.titleMedium,
            ),
            Text(
              chantAnswerLine(l10n, chant),
              textAlign: TextAlign.center,
              style: theme.labelLarge,
            ),
            if (gesture != null) ...[
              const SizedBox(height: PoseGoSpace.sm),
              ClipRRect(
                key: ChantKeys.gestureThumb,
                borderRadius: BorderRadius.circular(PoseGoRadius.photo),
                child: SizedBox(
                  width: 72,
                  child: AspectRatio(
                    aspectRatio: PosePhoto.aspectRatio,
                    child: PosePhoto(pose: gesture),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 開口號選擇面板；選定後直接寫進 [ChantSettings]。
Future<void> showChantSheet(
  BuildContext context, {
  required List<GroupChant> chants,
  required ChantSettings settings,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (context) => ChantSheet(chants: chants, settings: settings),
);

/// 口號選擇面板：最上面「隨機」，下面依分組列出全部口號，可搜尋。
class ChantSheet extends StatefulWidget {
  const ChantSheet({super.key, required this.chants, required this.settings});

  final List<GroupChant> chants;
  final ChantSettings settings;

  @override
  State<ChantSheet> createState() => _ChantSheetState();
}

class _ChantSheetState extends State<ChantSheet> {
  String _query = '';

  void _pick(String? id) {
    widget.settings.select(id);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final q = _query.trim().toLowerCase();
    final matched = [
      for (final c in widget.chants)
        if (q.isEmpty ||
            c.prompt.toLowerCase().contains(q) ||
            c.answer.toLowerCase().contains(q))
          c,
    ];
    final groups = GroupChantStore.grouped(matched);
    final selectedId = widget.settings.selectedId;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: PoseGoSpace.lg,
          right: PoseGoSpace.lg,
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: Column(
            key: ChantKeys.sheet,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.chantSheetTitle, style: theme.titleMedium),
              const SizedBox(height: PoseGoSpace.sm),
              TextField(
                key: ChantKeys.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: l10n.chantSearchHint,
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: PoseGoSpace.sm),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    if (q.isEmpty)
                      ListTile(
                        key: ChantKeys.random,
                        leading: const Icon(Icons.shuffle_rounded),
                        title: Text(l10n.chantRandom),
                        trailing: selectedId == null
                            ? const Icon(Icons.check_rounded)
                            : null,
                        onTap: () => _pick(null),
                      ),
                    if (matched.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(PoseGoSpace.lg),
                        child: Text(
                          l10n.chantNoResult,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    for (final entry in groups.entries) ...[
                      Padding(
                        padding: const EdgeInsets.only(
                          top: PoseGoSpace.sm,
                          bottom: PoseGoSpace.xs,
                        ),
                        child: Text(
                          chantGroupLabel(l10n, entry.key),
                          style: theme.labelLarge,
                        ),
                      ),
                      for (final c in entry.value)
                        ListTile(
                          key: ChantKeys.option(c.id),
                          dense: true,
                          title: Text(c.prompt),
                          subtitle: Text(c.answer),
                          trailing: selectedId == c.id
                              ? const Icon(Icons.check_rounded)
                              : null,
                          onTap: () => _pick(c.id),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
