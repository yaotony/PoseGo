import 'package:flutter/material.dart';

import '../../app/screen_keys.dart';
import '../../app/theme/posego_tokens.dart';
import '../../core/capture/composition_guide_settings.dart';
import '../../core/consent/consent_store.dart';
import '../../core/di/app_services.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/poses/pose_source.dart';
import '../../shared/poses/pose_source_banner.dart';
import '../capture/shutter_controller.dart';
import 'me_dialogs.dart';
import 'me_screen.dart';

/// 設定頁元件的 key，測試用（#94）。
abstract final class SettingsKeys {
  static const compositionDefault = Key('settings.composition');
  static Key compositionOption(CompositionMode? mode) =>
      Key('settings.composition.${mode?.slug ?? 'auto'}');
  static const countdown = Key('settings.countdown');
  static const burst = Key('settings.burst');
  static const grid = Key('settings.grid');
  static const mirrorFront = Key('settings.mirrorFront');
  static const chant = Key('settings.chant');
  static const chantSolo = Key('settings.chantSolo');
}

/// 設定（#94）：拍攝、隱私同意、無障礙、資料、語言分組。
/// 同意與無障礙開關沿用原本「我的」頁的 key，既有測試改成進這頁操作。
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int? _photoCount;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _refreshCount();
  }

  Future<void> _refreshCount() async {
    int count;
    try {
      count = await AppServicesScope.of(context).photoStore.count();
    } catch (_) {
      count = 0;
    }
    if (mounted) setState(() => _photoCount = count);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final services = AppServicesScope.of(context);
    final source = PoseSourceScope.of(context);
    final useApi = source.mode == PoseSourceMode.api;
    final count = _photoCount;
    final capture = services.captureSettings;
    final chant = services.chantSettings;
    final composition = services.compositionGuide;
    return Scaffold(
      key: ScreenKeys.settings,
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        padding: EdgeInsets.only(
          bottom: PoseGoSpace.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          MeSectionHeader(l10n.settingsSectionCapture),
          ValueListenableBuilder<CompositionMode?>(
            valueListenable: composition.chosen,
            builder: (context, chosen, _) => ListTile(
              key: SettingsKeys.compositionDefault,
              leading: const Icon(Icons.grid_3x3_rounded),
              title: Text(l10n.settingsCompositionDefault),
              subtitle: Text(
                chosen == null
                    ? l10n.settingsCompositionAuto
                    : chosen.label(l10n),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _pickComposition(context, composition),
            ),
          ),
          ListenableBuilder(
            listenable: capture,
            builder: (context, _) => Column(
              children: [
                _SegmentTile(
                  key: SettingsKeys.countdown,
                  icon: Icons.timer_outlined,
                  title: l10n.settingsCountdown,
                  options: ShutterController.secondsOptions,
                  selected: capture.countdownSeconds,
                  label: (s) => s == 0
                      ? l10n.captureTimerOff
                      : l10n.captureTimerSeconds(s),
                  onChanged: capture.setCountdownSeconds,
                ),
                _SegmentTile(
                  key: SettingsKeys.burst,
                  icon: Icons.burst_mode_outlined,
                  title: l10n.settingsBurst,
                  options: ShutterController.burstOptions,
                  selected: capture.burst,
                  label: l10n.captureBurstCount,
                  onChanged: capture.setBurst,
                ),
                SwitchListTile(
                  key: SettingsKeys.grid,
                  secondary: const Icon(Icons.grid_on_outlined),
                  title: Text(l10n.settingsGrid),
                  subtitle: Text(l10n.settingsGridValue),
                  value: capture.grid,
                  onChanged: capture.setGrid,
                ),
                SwitchListTile(
                  key: SettingsKeys.mirrorFront,
                  secondary: const Icon(Icons.flip_outlined),
                  title: Text(l10n.settingsMirrorFront),
                  subtitle: Text(l10n.settingsMirrorFrontValue),
                  value: capture.mirrorFront,
                  onChanged: capture.setMirrorFront,
                ),
                ListenableBuilder(
                  listenable: chant,
                  builder: (context, _) => Column(
                    children: [
                      SwitchListTile(
                        key: SettingsKeys.chant,
                        secondary: const Icon(Icons.campaign_outlined),
                        title: Text(l10n.settingsChant),
                        subtitle: Text(l10n.settingsChantValue),
                        value: chant.enabled,
                        onChanged: chant.setEnabled,
                      ),
                      SwitchListTile(
                        key: SettingsKeys.chantSolo,
                        secondary: const Icon(Icons.person_outline),
                        title: Text(l10n.settingsChantSolo),
                        subtitle: Text(l10n.settingsChantSoloValue),
                        value: chant.showForSolo,
                        onChanged: chant.enabled ? chant.setShowForSolo : null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          MeSectionHeader(l10n.meSectionConsent),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: Text(l10n.mePrivacy),
            subtitle: Text(l10n.mePrivacyValue),
          ),
          // 同意狀態變動（撤回、重新同意）立即反映在狀態列與拍攝畫面。
          ListenableBuilder(
            listenable: services.consent,
            builder: (context, _) => Column(
              children: [
                ConsentTile(
                  switchKey: MeScreenKeys.liveCoach,
                  icon: Icons.accessibility_new,
                  title: l10n.meLiveCoach,
                  description: l10n.meLiveCoachValue,
                  purpose: ConsentPurpose.onDeviceLiveCoach,
                  store: services.consent,
                ),
                ConsentTile(
                  switchKey: MeScreenKeys.cloudAnalysis,
                  icon: Icons.cloud_outlined,
                  title: l10n.meCloudAnalysis,
                  description: l10n.meCloudAnalysisValue,
                  purpose: ConsentPurpose.cloudPhotoAnalysis,
                  store: services.consent,
                ),
                ConsentTile(
                  switchKey: MeScreenKeys.photoLocation,
                  icon: Icons.location_on_outlined,
                  title: l10n.mePhotoLocation,
                  description: l10n.mePhotoLocationValue,
                  purpose: ConsentPurpose.photoLocation,
                  store: services.consent,
                ),
              ],
            ),
          ),
          MeSectionHeader(l10n.meSectionAccessibility),
          ListenableBuilder(
            listenable: services.accessibility,
            builder: (context, _) {
              final a11y = services.accessibility;
              return Column(
                children: [
                  SwitchListTile(
                    key: MeScreenKeys.voice,
                    secondary: const Icon(Icons.record_voice_over_outlined),
                    title: Text(l10n.meA11yVoice),
                    subtitle: Text(l10n.meA11yVoiceValue),
                    value: a11y.voiceGuidance,
                    onChanged: a11y.setVoiceGuidance,
                  ),
                  SwitchListTile(
                    key: MeScreenKeys.haptics,
                    secondary: const Icon(Icons.vibration),
                    title: Text(l10n.meA11yHaptics),
                    subtitle: Text(l10n.meA11yHapticsValue),
                    value: a11y.haptics,
                    onChanged: a11y.setHaptics,
                  ),
                  SwitchListTile(
                    key: MeScreenKeys.largeText,
                    secondary: const Icon(Icons.text_increase),
                    title: Text(l10n.meA11yLargeText),
                    subtitle: Text(l10n.meA11yLargeTextValue),
                    value: a11y.largeText,
                    onChanged: a11y.setLargeText,
                  ),
                ],
              );
            },
          ),
          MeSectionHeader(l10n.settingsSectionData),
          // 姿勢資料來源：預設本機 catalog，開啟後改讀 API（連不上時退回本機並提示）。
          SwitchListTile(
            key: PoseSourceKeys.toggle,
            secondary: const Icon(Icons.cloud_outlined),
            title: Text(l10n.poseSourceTitle),
            subtitle: Text(
              useApi
                  ? l10n.poseSourceApiSubtitle
                  : l10n.poseSourceLocalSubtitle,
            ),
            value: useApi,
            onChanged: (value) => source.setMode(
              value ? PoseSourceMode.api : PoseSourceMode.local,
            ),
          ),
          ListTile(
            key: MeKeys.clearPhotos,
            leading: const Icon(Icons.delete_sweep_outlined),
            title: Text(l10n.meClearPhotos),
            subtitle: count == null
                ? null
                : Text(
                    count == 0
                        ? l10n.meClearPhotosEmpty
                        : l10n.meClearPhotosValue(count),
                  ),
            // 沒有照片時不需要清除；載入中也先停用，避免對話框顯示錯誤張數。
            enabled: count != null && count > 0,
            onTap: () async {
              if (await MeDialogs.clearPhotos(
                context,
                services,
                count: count ?? 0,
              )) {
                await _refreshCount();
              }
            },
          ),
          MeSectionHeader(l10n.settingsSectionLanguage),
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(l10n.meLanguage),
            subtitle: Text(l10n.meLanguageValue),
          ),
        ],
      ),
    );
  }

  Future<void> _pickComposition(
    BuildContext context,
    CompositionGuideSettings composition,
  ) async {
    final l10n = AppLocalizations.of(context);
    final picked = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              key: SettingsKeys.compositionOption(null),
              leading: Icon(
                composition.chosen.value == null
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
              ),
              title: Text(l10n.settingsCompositionAuto),
              onTap: () => Navigator.of(context).pop(_Auto()),
            ),
            for (final mode in CompositionMode.values)
              ListTile(
                key: SettingsKeys.compositionOption(mode),
                leading: Icon(
                  composition.chosen.value == mode
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                ),
                title: Text(mode.label(l10n)),
                onTap: () => Navigator.of(context).pop(mode),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    composition.choose(picked is CompositionMode ? picked : null);
  }
}

/// 「自動」在 bottom sheet 的回傳值（null 代表使用者沒選就關掉）。
class _Auto {}

/// 一列標題加分段按鈕（倒數、連拍）。
class _SegmentTile extends StatelessWidget {
  const _SegmentTile({
    super.key,
    required this.icon,
    required this.title,
    required this.options,
    required this.selected,
    required this.label,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final List<int> options;
  final int selected;
  final String Function(int) label;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: PoseGoSpace.xs),
        child: SegmentedButton<int>(
          showSelectedIcon: false,
          segments: [
            for (final o in options)
              ButtonSegment(value: o, label: Text(label(o))),
          ],
          selected: {selected},
          onSelectionChanged: (s) => onChanged(s.single),
        ),
      ),
    );
  }
}
