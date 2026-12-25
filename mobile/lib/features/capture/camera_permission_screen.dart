import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/screen_keys.dart';
import '../../core/camera/camera_permission.dart';
import '../../core/di/app_services.dart';
import '../../l10n/app_localizations.dart';

/// 權限畫面按鈕的 key，測試用。
abstract final class PermissionKeys {
  static const allow = Key('permission.allow');
  static const retry = Key('permission.retry');
  static const openSettings = Key('permission.openSettings');
  static const granted = Key('permission.granted');
  static const startCapture = Key('permission.startCapture');
  static const denied = Key('permission.denied');
}

enum _Phase { explain, requesting, granted, denied, blocked }

/// 相機權限說明頁。
///
/// 四種權限狀態各有對應畫面：
/// - 未詢問：先說明相機的用途與隱私承諾，使用者按下「允許相機」才呼叫系統權限請求；
///   進入畫面時不查詢、不請求任何權限。
/// - 允許：顯示「開始腳架拍攝」。
/// - 拒絕：說明如何到系統設定開啟，也可以再試一次。
/// - 永久拒絕（或受限制）：系統不會再跳對話框，只能前往設定；回到 App 時重新查詢。
class CameraPermissionScreen extends StatefulWidget {
  const CameraPermissionScreen({
    super.key,
    this.initiallyBlocked = false,
    this.poseId,
  });

  /// 是否一進來就顯示永久拒絕畫面（拍攝畫面查到永久拒絕時導過來）。
  final bool initiallyBlocked;

  /// 允許後進入拍攝畫面時要對齊的姿勢。
  final String? poseId;

  @override
  State<CameraPermissionScreen> createState() => _CameraPermissionScreenState();
}

class _CameraPermissionScreenState extends State<CameraPermissionScreen>
    with WidgetsBindingObserver {
  late _Phase _phase = widget.initiallyBlocked
      ? _Phase.blocked
      : _Phase.explain;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 使用者從系統設定回來時重新查詢（查詢不會跳出對話框）。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        (_phase == _Phase.denied || _phase == _Phase.blocked)) {
      _refreshStatus();
    }
  }

  CameraPermissionGateway get _gateway =>
      AppServicesScope.of(context).cameraPermission;

  Future<void> _refreshStatus() async {
    final status = await _gateway.status();
    if (!mounted) return;
    if (status == CameraPermissionStatus.granted) {
      setState(() => _phase = _Phase.granted);
    }
  }

  Future<void> _request() async {
    setState(() => _phase = _Phase.requesting);
    final status = await _gateway.request();
    if (!mounted) return;
    setState(() => _phase = _phaseFor(status));
  }

  static _Phase _phaseFor(CameraPermissionStatus status) {
    switch (status) {
      case CameraPermissionStatus.granted:
        return _Phase.granted;
      case CameraPermissionStatus.denied:
      case CameraPermissionStatus.unknown:
        return _Phase.denied;
      case CameraPermissionStatus.permanentlyDenied:
      case CameraPermissionStatus.restricted:
        return _Phase.blocked;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      key: ScreenKeys.cameraPermission,
      appBar: AppBar(title: Text(l10n.permissionTitle)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: switch (_phase) {
            _Phase.explain || _Phase.requesting => _Explain(
              requesting: _phase == _Phase.requesting,
              onAllow: _request,
            ),
            _Phase.granted => _Result(
              key: PermissionKeys.granted,
              icon: Icons.check_circle_outline,
              title: l10n.permissionGrantedTitle,
              body: l10n.permissionGrantedBody,
              actions: [
                FilledButton(
                  key: PermissionKeys.startCapture,
                  onPressed: () => context.pushReplacement(
                    Routes.captureSessionFor(widget.poseId),
                  ),
                  child: Text(l10n.permissionStartCapture),
                ),
              ],
            ),
            _Phase.denied || _Phase.blocked => _Result(
              key: PermissionKeys.denied,
              icon: Icons.no_photography_outlined,
              title: _phase == _Phase.blocked
                  ? l10n.permissionBlockedTitle
                  : l10n.permissionDeniedTitle,
              body: _phase == _Phase.blocked
                  ? l10n.permissionBlockedBody
                  : l10n.permissionDeniedBody,
              actions: [
                FilledButton(
                  key: PermissionKeys.openSettings,
                  onPressed: _gateway.openSettings,
                  child: Text(l10n.permissionOpenSettings),
                ),
                if (_phase == _Phase.denied) ...[
                  const SizedBox(height: 12),
                  OutlinedButton(
                    key: PermissionKeys.retry,
                    onPressed: _request,
                    child: Text(l10n.permissionRetry),
                  ),
                ],
              ],
            ),
          },
        ),
      ),
    );
  }
}

class _Explain extends StatelessWidget {
  const _Explain({required this.requesting, required this.onAllow});

  final bool requesting;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            children: [
              const Icon(Icons.photo_camera_outlined, size: 80),
              const SizedBox(height: 16),
              Text(
                l10n.permissionHeadline,
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              _Purpose(
                icon: Icons.crop_free,
                text: l10n.permissionPurposePreview,
              ),
              _Purpose(
                icon: Icons.accessibility_new,
                text: l10n.permissionPurposeCoach,
              ),
              _Purpose(
                icon: Icons.lock_outline,
                text: l10n.permissionPurposePrivacy,
              ),
            ],
          ),
        ),
        FilledButton(
          key: PermissionKeys.allow,
          onPressed: requesting ? null : onAllow,
          child: Text(l10n.permissionAllow),
        ),
      ],
    );
  }
}

class _Purpose extends StatelessWidget {
  const _Purpose({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(text, style: Theme.of(context).textTheme.bodyLarge),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.actions = const [],
  });

  final IconData icon;
  final String title;
  final String body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 80),
              const SizedBox(height: 16),
              Text(
                title,
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                body,
                style: theme.textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        ...actions,
      ],
    );
  }
}
