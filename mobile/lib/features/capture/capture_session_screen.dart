import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/screen_keys.dart';
import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../app/theme/posego_typography.dart';
import '../../core/accessibility/capture_feedback.dart';
import '../../core/capture/capture_settings.dart';
import '../../core/capture/composition_guide_settings.dart';
import '../../core/capture/group_chant.dart';
import '../../core/pose/blazepose_topology.dart';
import '../../core/pose/pose_estimator.dart';
import '../../core/camera/camera_lens.dart';
import '../../core/camera/camera_permission.dart';
import '../../core/camera/camera_service.dart';
import '../../core/consent/consent_store.dart';
import '../../core/di/app_services.dart';
import '../../core/membership/membership_gate.dart';
import '../../core/membership/membership_policy.dart';
import '../../core/pose/coach/pose_reference_repository.dart';
import '../../core/sync/capture_session_record.dart';
import '../../core/sync/capture_session_recorder.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/poses/pose.dart';
import '../../shared/poses/pose_copy.dart';
import '../../shared/poses/pose_landmarks.dart';
import '../../shared/poses/pose_source.dart';
import '../../shared/widgets/sticker_card.dart';
import 'auto_countdown_controller.dart';
import 'capture_controls.dart';
import 'capture_focus_layer.dart';
import 'capture_overlays.dart';
import 'pose_target.dart';
import 'chant_widgets.dart';
import 'coach_prompt_controller.dart';
import 'coach_prompt_panel.dart';
import 'live_pose_coach_controller.dart';
import 'live_pose_overlay.dart';
import 'shutter_controller.dart';

/// 拍攝畫面元件的 key，測試用。
abstract final class CaptureSessionKeys {
  static const close = Key('capture.close');
  static const poseLabel = Key('capture.poseLabel');
  static const countdown = Key('capture.countdown');
  static const compositionOverlay = Key('capture.compositionOverlay');
  static const photoLocationPrompt = Key('capture.photoLocation.prompt');
  static const photoLocationAccept = Key('capture.photoLocation.accept');
  static const photoLocationDecline = Key('capture.photoLocation.decline');
  static const compositionBar = Key('capture.compositionBar');
  static const compositionHint = Key('capture.compositionHint');
  static Key compositionChip(CompositionMode? mode) =>
      Key('capture.composition.${mode?.slug ?? 'auto'}');
  static const coachAdjust = CoachPromptKeys.adjust;
  static const coachAchieved = CoachPromptKeys.achieved;
  static const timer = CaptureControlKeys.timer;
  static const flip = CaptureControlKeys.flip;
  static const shutter = CaptureControlKeys.shutter;
  static const autoCountdown = CaptureControlKeys.autoCountdown;
  static const skeleton = Key('capture.skeleton');
  static const cameraError = Key('capture.cameraError');
  static const cameraRetry = Key('capture.cameraRetry');
}

/// 腳架拍攝畫面。
///
/// 全幅預覽（[AppServices.camera] 的 `buildPreview`）、三分格線、
/// 白色骨架導引、右上黃色倒數貼紙、左下提示區、底部白色控制列。
/// 即時骨架由 [LivePoseOverlay] 負責；它把每個畫面交給 [CoachPromptController]
/// 與這個姿勢經人工審核的參考姿勢比對，提示區（[CoachPromptPanel]）同時只顯示一條
/// 修正提示、「姿勢到位」或「即時教練暫停」。未審核的姿勢只畫骨架、不出提示。
/// 手動快門永遠在控制列中央，不依賴 AI。
///
/// 非 release 版長按姿勢名牌會錄製 2 秒的關鍵點，產生參考姿勢 JSON 並複製到
/// 剪貼簿（審核流程見 docs/COACH_REFERENCE_POSES.md）。
///
/// 相機生命週期：進入畫面先查詢權限（不跳系統對話框），未允許就換成權限說明頁；
/// 允許才開啟相機。App 進背景（inactive／hidden／paused）時釋放相機，回前景重新
/// 開啟；離開畫面時釋放相機。
class CaptureSessionScreen extends StatefulWidget {
  const CaptureSessionScreen({super.key, this.poseId});

  /// 要對齊的姿勢；未提供時用預設示範姿勢。
  final String? poseId;

  /// 示範照關鍵點（#113），姿勢目標由它產生。測試可換成讀不到資產的 store。
  static PoseLandmarksStore landmarksStore = PoseLandmarksStore();

  /// 計時器可選的秒數（產品規格：3／5／10 秒）。
  static const timerOptions = ShutterController.secondsOptions;

  @override
  State<CaptureSessionScreen> createState() => _CaptureSessionScreenState();
}

enum _CameraPhase { checking, ready, error }

class _CaptureSessionScreenState extends State<CaptureSessionScreen>
    with WidgetsBindingObserver {
  _CameraPhase _phase = _CameraPhase.checking;
  bool _suspended = false;
  late CameraService _camera;
  late CameraPermissionGateway _permission;
  ShutterController? _shutterController;
  final CoachPromptController _coach = CoachPromptController();
  late final AutoCountdownController _auto;
  bool _referenceLoaded = false;
  PoseReferenceRepository? _references;
  String? _referenceSlug;

  // 這次拍攝的 metadata（離開畫面時上傳，見 [dispose]）。
  // 張數只算實際存檔的照片（stub 相機沒有檔案，不算）。
  final _startedAt = DateTime.now();
  int _photoCount = 0;
  bool _usedCountdown = false;

  // 構圖輔助（#83）：最近一次偵測到的鼻子位置（影格座標）與影格長寬比。
  Offset? _face;
  double? _faceAspect;
  bool _faceOnTarget = false;
  bool _spiralFlipped = false;
  // 換鏡頭或重開相機時讓對焦層回到自動（#86）。
  int _focusResetToken = 0;
  late CompositionGuideSettings _composition;
  late MembershipGate _gate;
  late CaptureSettings _captureSettings;

  // 團體口號（#102）：清單載入後才有；隨機模式在每次倒數開始時抽一則並固定到拍完。
  late ChantSettings _chantSettings;
  late GroupChantStore _chantStore;
  late CaptureFeedback _feedback;
  List<GroupChant> _chants = const [];
  GroupChant? _randomPick;
  bool _wasCounting = false;
  bool _chantSpoken = false;

  /// 這次倒數已念到的秒數（避免同一秒重複念）。
  int? _lastSpokenTick;
  final _random = math.Random();
  CaptureSessionRecorder? _recorder;
  Pose? _pose; // 最近一次畫出來的姿勢（dispose 時不能再讀 context）

  /// 倒數、連拍與手動快門的狀態；服務就緒後才建立。
  ShutterController get _shutter => _shutterController!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _auto = AutoCountdownController(
      onStart: () => unawaited(_startAutoCountdown()),
      // 只取消自動啟動的那一次；原因由提示區顯示，不跳 snackbar。
      onCancel: () => _shutter.cancel(),
    );
    _coach.addListener(_syncAutoCountdown);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppServicesScope.of(context);
    _camera = services.camera;
    _permission = services.cameraPermission;
    _composition = services.compositionGuide;
    _composition.chosen.addListener(_onCompositionChanged);
    _recorder = services.captureSessions;
    _shutterController ??= ShutterController(
      camera: _camera,
      store: services.photoStore,
      // 觸覺回饋走 services.feedback，使用者在「我的」關閉後就不再震動。
      haptic: () => services.feedback.haptic(HapticKind.shutter),
      metadata: services.photoMetadata,
      location: services.location,
      consent: services.consent,
      // 倒數與連拍的初始值來自設定頁（#94）；設定面板改動時 _onShutterChanged 寫回。
      seconds: services.captureSettings.countdownSeconds,
      burst: services.captureSettings.burst,
    )..addListener(_onShutterChanged);
    _captureSettings = services.captureSettings;
    _captureSettings.addListener(_onCaptureSettingsChanged);
    _feedback = services.feedback;
    _chantSettings = services.chantSettings;
    _chantSettings
      ..removeListener(_onChantSettingsChanged)
      ..addListener(_onChantSettingsChanged);
    if (_chants.isEmpty) {
      _chantStore = services.groupChants;
      unawaited(_loadChants());
    }
    // 會員閘門（#96）：會員狀態變動時重新套用構圖、連拍與自動倒數的限制。
    _gate = services.membership;
    _gate
      ..removeListener(_onMembershipChanged)
      ..addListener(_onMembershipChanged);
    _enforceMembership();
    _references ??= PoseReferenceRepository(DefaultAssetBundle.of(context));
    unawaited(_loadReference());
  }

  @override
  void didUpdateWidget(CaptureSessionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.poseId != widget.poseId) unawaited(_loadReference());
  }

  /// 拍了至少一張才算一次拍攝。記錄失敗（或未登入）不影響離開畫面。
  void _recordSession() {
    final recorder = _recorder;
    if (_photoCount == 0 || recorder == null) return;
    final pose = _pose;
    if (pose == null) return;
    unawaited(
      recorder
          .record(
            CaptureSessionRecord(
              clientSessionId: CaptureSessionRecord.newClientSessionId(),
              poseSlug: pose.slug,
              sceneSlug: pose.scene.slug,
              startedAt: _startedAt,
              endedAt: DateTime.now(),
              photoCount: _photoCount,
              usedCountdown: _usedCountdown,
            ),
          )
          .catchError((Object e) => debugPrint('記錄拍攝 session 失敗：$e')),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _coach.removeListener(_syncAutoCountdown);
    _composition.chosen.removeListener(_onCompositionChanged);
    _captureSettings.removeListener(_onCaptureSettingsChanged);
    _chantSettings.removeListener(_onChantSettingsChanged);
    _gate.removeListener(_onMembershipChanged);
    _auto.dispose();
    _shutter
      ..removeListener(_onShutterChanged)
      ..dispose();
    unawaited(_camera.dispose());
    _coach.dispose();
    _recordSession();
    super.dispose();
  }

  Future<void> _loadChants() async {
    final chants = await _chantStore.load();
    if (!mounted || chants.isEmpty) return;
    setState(() => _chants = chants);
  }

  void _onChantSettingsChanged() {
    if (mounted) setState(() {});
  }

  /// 這個姿勢要不要顯示口號：開關開啟，且 2 人以上（或設定了單人也顯示）。
  bool _chantVisible(Pose pose) =>
      _chantSettings.enabled &&
      (pose.people >= 2 || _chantSettings.showForSolo);

  /// 目前選定的口號；null＝隨機模式（或清單還沒載入）。
  GroupChant? get _selectedChant {
    final id = _chantSettings.selectedId;
    if (id == null) return null;
    for (final c in _chants) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// 這次倒數用的口號：選定的，或隨機模式這次抽到的。
  GroupChant? get _activeChant =>
      _chantSettings.selectedId == null ? _randomPick : _selectedChant;

  /// 倒數開始時抽籤、剩 2 秒時念問句；離開倒數就重置。
  void _updateChantCountdown() {
    _speakChantPrompt();
    // 口號先判斷：問句念出的同一刻不再念數字。
    _speakCountdownTick(_shutter.isCounting);
  }

  void _speakChantPrompt() {
    final counting = _shutter.isCounting;
    final pose = _pose;
    if (counting && !_wasCounting) {
      _chantSpoken = false;
      _lastSpokenTick = null;
      if (_chantSettings.selectedId == null && _chants.isNotEmpty) {
        setState(() => _randomPick = _chants[_random.nextInt(_chants.length)]);
      }
    }
    _wasCounting = counting;
    if (!counting || _chantSpoken || pose == null || !_chantVisible(pose)) {
      return;
    }
    final remaining = _shutter.remaining;
    if (remaining > 2 || remaining <= 0) return;
    final chant = _activeChant;
    if (chant == null) return;
    _chantSpoken = true;
    unawaited(_feedback.speak(chant.prompt));
  }

  /// 倒數最後 3 秒每秒念一次數字。口號問句已經念出（剩 2 秒）後不再念，避免截斷問句。
  void _speakCountdownTick(bool counting) {
    if (!counting || _chantSpoken) return;
    final remaining = _shutter.remaining;
    if (remaining < 1 || remaining > 3 || remaining == _lastSpokenTick) return;
    _lastSpokenTick = remaining;
    unawaited(_feedback.speak('$remaining'));
  }

  /// 載入這個姿勢的參考姿勢；沒有檔案或未審核時提示區不出修正提示。
  Future<void> _loadReference() async {
    final slug = PoseSourceScope.of(context).byIdOrDefault(widget.poseId).slug;
    if (slug == _referenceSlug) return;
    _referenceSlug = slug;
    _referenceLoaded = false;
    _coach.setReference(null);
    final reference = await _references!.load(slug);
    if (!mounted || _referenceSlug != slug) return;
    _coach.setReference(reference);
    _referenceLoaded = true;
    _syncAutoCountdown();
  }

  /// 把提示區的狀態（能不能出提示、姿勢是否到位）交給自動倒數判定。
  void _syncAutoCountdown() {
    final status = _coach.status;
    final AutoCountdownUnavailable? unavailable;
    if (status == LiveCoachStatus.off) {
      unavailable = AutoCountdownUnavailable.coachOff;
    } else if (status.isPaused) {
      unavailable = AutoCountdownUnavailable.coachPaused;
    } else if (_referenceLoaded && !_coach.coachable) {
      // 參考姿勢載入完才判斷，避免載入中閃一下「沒有標準」。
      unavailable = AutoCountdownUnavailable.notCoachable;
    } else {
      unavailable = null;
    }
    _auto.update(
      unavailable: unavailable,
      achieved: _coach.cue?.isAchieved ?? false,
    );
  }

  /// 自動倒數達標：用目前選的秒數與連拍張數開始倒數（等同按下「開始倒數」）。
  Future<void> _startAutoCountdown() async {
    final outcome = await _shutter.startCountdown();
    _auto.countdownEnded();
    await _afterOutcome(outcome);
  }

  /// 倒數離開 counting（拍完、取消、手動快門接手）時通知自動倒數。
  void _onShutterChanged() {
    // 設定面板改了倒數或連拍：寫回設定（#94）。
    _captureSettings.setCountdownSeconds(_shutter.seconds);
    // 非會員被強制成 1 張時不寫回，保留使用者原本的偏好（會員恢復後會回來）。
    if (MembershipPolicy.isAutoCountdownAndBurstUnlocked(_gate)) {
      _captureSettings.setBurst(_shutter.burst);
    }
    if (!_shutter.isCounting) _auto.countdownEnded();
    _updateChantCountdown();
  }

  /// 開發用隱藏功能：錄製參考姿勢並把 JSON 複製到剪貼簿。
  Future<void> _recordReference() async {
    final l10n = AppLocalizations.of(context);
    final slug = PoseSourceScope.of(context).byIdOrDefault(widget.poseId).slug;
    _showMessage(l10n.captureReferenceRecording);
    final recorded = await _coach.record(slug: slug);
    if (!mounted) return;
    if (recorded == null) {
      _showMessage(l10n.captureReferenceFailed);
      return;
    }
    final json = const JsonEncoder.withIndent('  ')
        .convert(recorded.reference.toJson());
    debugPrint('PoseGo reference pose ($slug):\n$json');
    await Clipboard.setData(ClipboardData(text: json));
    if (!mounted) return;
    _showMessage(l10n.captureReferenceCopied(recorded.frames));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        if (!_suspended) {
          _suspended = true;
          // 進背景時取消倒數，回來不會在使用者不知情下突然拍照。
          _shutter.cancel();
          unawaited(_camera.dispose());
        }
      case AppLifecycleState.resumed:
        if (_suspended) {
          _suspended = false;
          unawaited(_start());
        }
      case AppLifecycleState.detached:
        break;
    }
  }

  /// 查詢權限，允許才開啟相機；未允許就換成權限說明頁。
  Future<void> _start() async {
    if (!mounted) return;
    setState(() => _phase = _CameraPhase.checking);
    final CameraPermissionStatus status;
    try {
      // 與 onboarding、權限說明頁看同一個 gateway，只查詢不跳對話框。
      status = await _permission.status();
    } catch (_) {
      if (mounted) setState(() => _phase = _CameraPhase.error);
      return;
    }
    if (!mounted || _suspended) return;
    if (status != CameraPermissionStatus.granted) {
      context.pushReplacement(
        Routes.capturePermissionFor(
          blocked:
              status == CameraPermissionStatus.permanentlyDenied ||
              status == CameraPermissionStatus.restricted,
          poseId: widget.poseId,
        ),
      );
      return;
    }
    // 相機權限之後、拍攝畫面之前：沒有有效的裝置端辨識同意紀錄就先詢問。
    final consent = AppServicesScope.of(context).consent;
    if (consent.needsPrompt(ConsentPurpose.onDeviceLiveCoach)) {
      context.pushReplacement(Routes.captureConsentFor(widget.poseId));
      return;
    }
    try {
      await _camera.initialize();
      if (!mounted) return;
      setState(() => _phase = _CameraPhase.ready);
    } catch (_) {
      if (!mounted || _suspended) return;
      setState(() => _phase = _CameraPhase.error);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// 手動快門：任何狀態都可以按，相機沒開時給提示而不是停用按鈕。
  Future<void> _onShutter() => _handle(_shutter.shutterNow());

  /// 唯一的快門鍵（#85）：倒數中按＝立刻拍；倒數設「關」直接拍；否則開始倒數。
  /// 第一次拍照前先問一次要不要把位置寫進照片（#87）。
  Future<void> _onShutterPressed() async {
    if (!_shutter.isCounting) await _askPhotoLocationOnce();
    if (!mounted) return;
    if (_shutter.isCounting || _shutter.seconds == 0) return _onShutter();
    return _onStartCountdown();
  }

  Future<void> _askPhotoLocationOnce() async {
    final consent = AppServicesScope.of(context).consent;
    if (!consent.needsPrompt(ConsentPurpose.photoLocation)) return;
    final l10n = AppLocalizations.of(context);
    final text = l10n.photoLocationPromptBody;
    final granted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: CaptureSessionKeys.photoLocationPrompt,
        title: Text(l10n.photoLocationPromptTitle),
        content: Text(text),
        actions: [
          TextButton(
            key: CaptureSessionKeys.photoLocationDecline,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.photoLocationPromptDecline),
          ),
          FilledButton(
            key: CaptureSessionKeys.photoLocationAccept,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.photoLocationPromptAccept),
          ),
        ],
      ),
    );
    if (!mounted) return;
    consent.setGranted(
      ConsentPurpose.photoLocation,
      granted ?? false,
      notice: ConsentNotice.fromText(locale: l10n.localeName, text: text),
      source: ConsentSource.prompt,
    );
  }

  Future<void> _openSettings() =>
      showCaptureSettings(context, controller: _shutter, autoCountdown: _auto);

  /// 開始倒數，倒數到 0 才拍；倒數中可以取消。
  Future<void> _onStartCountdown() async =>
      _afterOutcome(await _shutter.startCountdown(), viaCountdown: true);

  /// 取消倒數：取消後不會拍照。
  void _onCancelCountdown() {
    _shutter.cancel();
    _showMessage(AppLocalizations.of(context).captureCountdownCancelled);
  }

  Future<void> _handle(Future<ShutterOutcome> pending) async =>
      _afterOutcome(await pending);

  Future<void> _afterOutcome(
    ShutterOutcome outcome, {
    bool viaCountdown = false,
  }) async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    switch (outcome) {
      case ShutterCaptured(:final photos):
        final saved = photos.where((photo) => photo.filePath != null).length;
        _photoCount += saved;
        if (saved > 0 && viaCountdown) _usedCountdown = true;
        // stub 沒有實際檔案：維持示意提示。
        if (photos.every((photo) => photo.filePath == null)) {
          _showMessage(l10n.captureDemoNotice);
        } else {
          await context.push(Routes.captureReview, extra: photos);
        }
      case ShutterNotReady():
        _showMessage(l10n.captureCameraNotReady);
      case ShutterFailed():
        _showMessage(l10n.captureFailed);
      case ShutterCancelled():
      case ShutterIgnored():
        break;
    }
  }

  Future<void> _onFlip() async {
    final l10n = AppLocalizations.of(context);
    // 換鏡頭是 LensSwitchable 的能力，不在 CameraService 介面裡；stub 不支援。
    final camera = _camera;
    if (camera is! LensSwitchable) {
      _showMessage(l10n.captureDemoNotice);
      return;
    }
    final LensSwitchable switchable = camera as LensSwitchable;
    if (!switchable.canSwitchLens) {
      _showMessage(l10n.captureSingleLens);
      return;
    }
    try {
      await switchable.switchLens();
      if (mounted) {
        setState(() {
          _phase = _CameraPhase.ready;
          _focusResetToken++;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _phase = _CameraPhase.error);
    }
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.home);
    }
  }

  bool get _isFrontLens {
    final camera = _camera;
    if (camera is! LensSwitchable) return false;
    final LensSwitchable switchable = camera as LensSwitchable;
    return switchable.lens == CameraLens.front;
  }

  void _onCaptureSettingsChanged() {
    if (!mounted) return;
    _shutter.seconds = _captureSettings.countdownSeconds;
    _shutter.burst = MembershipPolicy.isAutoCountdownAndBurstUnlocked(_gate)
        ? _captureSettings.burst
        : MembershipPolicy.freeBurst;
    setState(() {});
  }

  /// 會員閘門（#96）：目前要顯示的構圖模式。非會員選到付費模式（含「自動」解析出的、
  /// 會員過期後之前選的）一律退回三分法。
  CompositionMode _modeFor(Pose? pose) =>
      MembershipPolicy.clampComposition(_composition.modeFor(pose), _gate);

  /// 會員閘門（#96）：非會員不能用「穩定後自動倒數」與連拍 3、5 張（手動倒數秒數不鎖）。
  void _enforceMembership() {
    if (MembershipPolicy.isAutoCountdownAndBurstUnlocked(_gate)) return;
    _auto.enabled = false;
    _shutter.burst = MembershipPolicy.freeBurst;
  }

  void _onMembershipChanged() {
    if (!mounted) return;
    if (MembershipPolicy.isAutoCountdownAndBurstUnlocked(_gate)) {
      // 會員恢復：連拍張數回到使用者原本的偏好。
      _shutter.burst = _captureSettings.burst;
    } else {
      _enforceMembership();
    }
    setState(() => _faceOnTarget = false);
  }

  void _onCompositionChanged() {
    if (mounted) setState(() => _faceOnTarget = false);
  }

  /// 收到新影格：記下鼻子位置，三分法模式下判斷臉是否在交點上，剛對上時震一下。
  void _onFrame(PoseFrame? frame, double? aspect) {
    Offset? face;
    if (frame != null) {
      for (final l in frame.landmarks) {
        if (l.index == BlazePose.nose && l.confidence >= 0.5) {
          face = Offset(l.x, l.y);
          break;
        }
      }
    }
    final size = MediaQuery.sizeOf(context);
    final mode = _modeFor(_pose);
    final onTarget =
        mode == CompositionMode.thirds &&
        CompositionGuidePainter.faceOnThirds(face, aspect, size);
    if (onTarget && !_faceOnTarget) {
      unawaited(AppServicesScope.of(context).feedback.haptic(HapticKind.tick));
    }
    if (face == _face && aspect == _faceAspect && onTarget == _faceOnTarget) {
      return;
    }
    setState(() {
      _face = face;
      _faceAspect = aspect;
      _faceOnTarget = onTarget;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final pose = PoseSourceScope.of(context).byIdOrDefault(widget.poseId);
    _pose = pose;
    final chantVisible = _chantVisible(pose);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        key: ScreenKeys.captureSession,
        backgroundColor: p.ink,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            // 骨架：寬約畫面 54%，頂端在畫面高度 30% 處（草稿 B）。
            final skeletonWidth = math.min(size.width * 0.54, 260.0);
            return Stack(
              fit: StackFit.expand,
              children: [
                // 前鏡頭鏡像（#94）：camera 套件的前鏡頭預覽預設像照鏡子，
                // 使用者關掉時再翻一次。後鏡頭不受影響。待實機確認方向。
                Transform.flip(
                  flipX: _isFrontLens && !_captureSettings.mirrorFront,
                  child: _camera.buildPreview(context),
                ),
                ValueListenableBuilder<CompositionMode?>(
                  valueListenable: _composition.chosen,
                  builder: (context, _, _) => IgnorePointer(
                    child: CustomPaint(
                      key: CaptureSessionKeys.compositionOverlay,
                      painter: CompositionGuidePainter(
                        mode: _modeFor(pose),
                        showGrid: _captureSettings.grid,
                        color: p.stickerEdge.withValues(alpha: 0.55),
                        accent: p.stickerYellow,
                        face: _face,
                        frameAspectRatio: _faceAspect,
                        onTarget: _faceOnTarget,
                        spiralFlipped: _spiralFlipped,
                      ),
                    ),
                  ),
                ),
                if (poseHasTarget(pose))
                  Positioned(
                    top: size.height * 0.3,
                    left: (size.width - skeletonWidth) / 2,
                    width: skeletonWidth,
                    child: IgnorePointer(
                      child: AspectRatio(
                        aspectRatio:
                            PoseSkeletonPainter.designSize.width /
                            PoseSkeletonPainter.designSize.height,
                        child: FutureBuilder<PoseLandmarks?>(
                          future: CaptureSessionScreen.landmarksStore.of(
                            pose.slug,
                          ),
                          initialData: CaptureSessionScreen.landmarksStore
                              .cachedOf(pose.slug),
                          builder: (context, snapshot) {
                            final landmarks = snapshot.data;
                            if (landmarks == null) {
                              return const SizedBox.shrink();
                            }
                            return CustomPaint(
                              key: CaptureSessionKeys.skeleton,
                              painter: PoseTargetPainter(
                                landmarks: landmarks,
                                color: p.stickerEdge.withValues(alpha: 0.85),
                                shadowColor: p.ink.withValues(alpha: 0.35),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                LivePoseOverlay(
                  cameraReady: _phase == _CameraPhase.ready,
                  coach: _coach,
                  onFrame: _onFrame,
                ),
                CaptureFocusLayer(
                  camera: _camera,
                  cameraReady: _phase == _CameraPhase.ready,
                  resetToken: _focusResetToken,
                ),
                if (_phase == _CameraPhase.error) _CameraError(onRetry: _start),
                SafeArea(
                  bottom: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TopBar(
                        poseLabel: l10n.capturePoseTripodMode(
                          PoseCopy.forPose(l10n, pose).name,
                        ),
                        onClose: _close,
                        onPoseLabelLongPress: kReleaseMode
                            ? null
                            : _recordReference,
                      ),
                      const SizedBox(height: PoseGoSpace.sm),
                      ValueListenableBuilder<CompositionMode?>(
                        valueListenable: _composition.chosen,
                        builder: (context, _, _) => _CompositionHint(
                          mode: _modeFor(pose),
                          onTarget: _faceOnTarget,
                        ),
                      ),
                      if (chantVisible) ...[
                        const SizedBox(height: PoseGoSpace.sm),
                        ChantHint(chant: _activeChant),
                      ],
                      const SizedBox(height: PoseGoSpace.sm),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 22),
                          child: ListenableBuilder(
                            listenable: _shutter,
                            builder: (context, _) =>
                                _shutter.isCounting || _shutter.seconds == 0
                                ? const SizedBox.square(dimension: 120)
                                : _CountdownSticker(seconds: _shutter.seconds),
                          ),
                        ),
                      ),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.only(
                          left: PoseGoSpace.gutter,
                        ),
                        child: CoachPromptPanel(
                          controller: _coach,
                          autoCountdown: _auto,
                        ),
                      ),
                      const SizedBox(height: PoseGoSpace.sm),
                      if (chantVisible) ...[
                        ChantChipRow(
                          selected: _selectedChant,
                          onTap: () => showChantSheet(
                            context,
                            chants: _chants,
                            settings: _chantSettings,
                          ),
                        ),
                        const SizedBox(height: PoseGoSpace.xs),
                      ],
                      ValueListenableBuilder<CompositionMode?>(
                        valueListenable: _composition.chosen,
                        builder: (context, chosen, _) => _CompositionBar(
                          // 會員閘門（#96）：鎖住的模式選不了，點了進訂閱頁。
                          gate: _gate,
                          chosen: chosen,
                          auto: MembershipPolicy.clampComposition(
                            CompositionGuideSettings.defaultFor(pose),
                            _gate,
                          ),
                          onChanged: _composition.choose,
                          onLockedTap: () => context.push(Routes.membership),
                          spiralFlipped: _spiralFlipped,
                          onFlipSpiral: () =>
                              setState(() => _spiralFlipped = !_spiralFlipped),
                        ),
                      ),
                      const SizedBox(height: PoseGoSpace.sm),
                      CaptureControlBar(
                        controller: _shutter,
                        onShutter: _onShutterPressed,
                        onFlip: _onFlip,
                        onOpenSettings: _openSettings,
                      ),
                    ],
                  ),
                ),
                CountdownOverlay(
                  controller: _shutter,
                  onCancel: _onCancelCountdown,
                  chant: chantVisible ? _activeChant : null,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 相機打不開時蓋在預覽上的說明與重試鈕；控制列（含快門）仍可操作。
class _CameraError extends StatelessWidget {
  const _CameraError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: PoseGoSpace.gutter),
        child: StickerCard(
          key: CaptureSessionKeys.cameraError,
          padding: const EdgeInsets.all(PoseGoSpace.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.no_photography_outlined, size: 40, color: p.ink),
              const SizedBox(height: PoseGoSpace.sm),
              Text(
                l10n.captureCameraUnavailable,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: PoseGoSpace.md),
              FilledButton(
                key: CaptureSessionKeys.cameraRetry,
                onPressed: onRetry,
                child: Text(l10n.captureCameraRetry),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.poseLabel,
    required this.onClose,
    this.onPoseLabelLongPress,
  });

  final String poseLabel;
  final VoidCallback onClose;

  /// 長按姿勢名牌（開發用錄製參考姿勢；release 版為 null）。
  final VoidCallback? onPoseLabelLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        PoseGoSpace.gutter,
        PoseGoSpace.sm,
        PoseGoSpace.gutter,
        0,
      ),
      child: Row(
        children: [
          IconButton(
            key: CaptureSessionKeys.close,
            tooltip: l10n.captureClose,
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded),
          ),
          const SizedBox(width: PoseGoSpace.md),
          Flexible(
            child: GestureDetector(
              onLongPress: onPoseLabelLongPress,
              child: StickerCard(
                key: CaptureSessionKeys.poseLabel,
                angle: -2,
                edgeWidth: PoseGoSticker.edgeSmall,
                borderRadius: PoseGoRadius.stickerSmall,
                elevation: StickerElevation.low,
                padding: const EdgeInsets.symmetric(
                  horizontal: PoseGoSpace.md,
                  vertical: PoseGoSpace.sm,
                ),
                child: Text(
                  poseLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 右上黃色圓形倒數貼紙。黃色＝「現在這一步」。
class _CountdownSticker extends StatelessWidget {
  const _CountdownSticker({required this.seconds});

  final int seconds;

  static const _size = 120.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return SizedBox.square(
      dimension: _size,
      child: StickerCard(
        key: CaptureSessionKeys.countdown,
        fill: p.currentStep,
        shape: BoxShape.circle,
        angle: 8,
        edgeWidth: PoseGoSticker.edgeCountdown,
        padding: EdgeInsets.zero,
        semanticLabel: l10n.captureCountdownSemantics(seconds),
        child: Center(
          child: Text(
            '$seconds',
            style: context.type.countdown.copyWith(
              fontSize: seconds >= 10 ? 60 : 72,
            ),
          ),
        ),
      ),
    );
  }
}

/// 構圖輔助的一句提示（姿勢名牌下方）；三分法模式臉在交點上時換成確認文字。
class _CompositionHint extends StatelessWidget {
  const _CompositionHint({required this.mode, required this.onTarget});

  final CompositionMode mode;
  final bool onTarget;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final text = onTarget && mode == CompositionMode.thirds
        ? l10n.compositionFaceOnTarget
        : mode.hint(l10n);
    if (text.isEmpty) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: PoseGoSpace.gutter),
        child: StickerCard(
          key: CaptureSessionKeys.compositionHint,
          fill: onTarget ? p.stickerYellow : null,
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

/// 構圖模式切換列：自動（依姿勢）、關、三分法、黃金螺旋、對角線、引導線、框中框、中心對稱。
class _CompositionBar extends StatelessWidget {
  const _CompositionBar({
    required this.gate,
    required this.chosen,
    required this.auto,
    required this.onChanged,
    required this.onLockedTap,
    required this.spiralFlipped,
    required this.onFlipSpiral,
  });

  final MembershipGate gate;
  final VoidCallback onLockedTap;
  final CompositionMode? chosen;
  final CompositionMode auto;
  final ValueChanged<CompositionMode?> onChanged;
  final bool spiralFlipped;
  final VoidCallback onFlipSpiral;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    bool locked(CompositionMode mode) =>
        !MembershipPolicy.isCompositionUnlocked(mode, gate);
    // 之前選的是現在鎖住的模式（會員過期）：視同「自動」，實際畫面已退回三分法。
    final selectedMode = chosen != null && locked(chosen!) ? null : chosen;
    final effective = MembershipPolicy.clampComposition(
      selectedMode ?? auto,
      gate,
    );
    final options = <(CompositionMode?, String)>[
      (null, l10n.compositionModeAuto(auto.label(l10n))),
      for (final m in CompositionMode.values) (m, m.label(l10n)),
    ];
    return SizedBox(
      key: CaptureSessionKeys.compositionBar,
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: PoseGoSpace.gutter),
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: PoseGoSpace.sm),
              child: Text(
                l10n.compositionLabel,
                style: Theme.of(context).textTheme.labelLarge!
                    .copyWith(color: Colors.white),
              ),
            ),
          ),
          for (final (mode, label) in options)
            Padding(
              padding: const EdgeInsets.only(right: PoseGoSpace.xs),
              child: ChoiceChip(
                key: CaptureSessionKeys.compositionChip(mode),
                label: Text(label),
                avatar: mode != null && locked(mode)
                    ? Icon(
                        Icons.lock_rounded,
                        size: 16,
                        semanticLabel: l10n.membershipRequiredSemantics,
                      )
                    : null,
                selected: selectedMode == mode,
                onSelected: (_) => mode != null && locked(mode)
                    ? onLockedTap()
                    : onChanged(mode),
              ),
            ),
          if (effective == CompositionMode.goldenSpiral)
            Padding(
              padding: const EdgeInsets.only(right: PoseGoSpace.xs),
              child: ActionChip(
                key: const Key('capture.composition.flip'),
                avatar: const Icon(Icons.flip, size: 18),
                label: Text(l10n.compositionFlipSpiral),
                onPressed: onFlipSpiral,
              ),
            ),
        ],
      ),
    );
  }
}
