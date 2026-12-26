import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import '../core/accessibility/accessibility_settings.dart';
import '../core/di/app_services.dart';
import '../l10n/app_localizations.dart';
import '../shared/poses/pose_filter.dart';
import '../shared/poses/pose_source.dart';
import 'app_router.dart';
import 'theme/app_theme.dart';

/// 支援的語系。第一個是預設語系：裝置語系不在清單內時使用繁體中文（台灣）。
const supportedAppLocales = <Locale>[
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant', countryCode: 'TW'),
  Locale('en'),
];

/// App 根 widget。
class PoseGoApp extends StatefulWidget {
  const PoseGoApp({
    super.key,
    required this.services,
    this.router,
    this.poseSource,
  });

  final AppServices services;

  /// 測試可注入自己的 router 以便導頁；未提供時建立預設 router。
  final GoRouter? router;

  /// 測試可注入姿勢資料來源（例如一開始就是 API 模式）；未提供時以 [services] 的
  /// API client 建立，預設讀本機 catalog。注入的 controller 由呼叫端負責 dispose。
  final PoseSourceController? poseSource;

  @override
  State<PoseGoApp> createState() => _PoseGoAppState();
}

class _PoseGoAppState extends State<PoseGoApp> {
  late final GoRouter _router = widget.router ?? createAppRouter();

  /// 首頁與圖鑑共用的姿勢篩選。
  final _poseFilter = PoseFilterController();

  /// 姿勢資料來源（本機 catalog／API）。
  late final PoseSourceController _poseSource =
      widget.poseSource ?? PoseSourceController(api: widget.services.poseApi);

  @override
  void dispose() {
    if (widget.router == null) _router.dispose();
    _poseFilter.dispose();
    if (widget.poseSource == null) _poseSource.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppServicesScope(
      services: widget.services,
      child: PoseSourceScope(
        controller: _poseSource,
        child: PoseFilterScope(
          controller: _poseFilter,
          child: MaterialApp.router(
            onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            routerConfig: _router,
            builder: (context, child) => ListenableBuilder(
              listenable: widget.services.accessibility,
              builder: (context, _) => _LargeTextScope(
                enabled: widget.services.accessibility.largeText,
                child: child ?? const SizedBox.shrink(),
              ),
            ),
            supportedLocales: supportedAppLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
          ),
        ),
      ),
    );
  }
}

/// 大字模式：在系統字級之上再放大 [AccessibilitySettings.largeTextFactor] 倍。
class _LargeTextScope extends StatelessWidget {
  const _LargeTextScope({required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final media = MediaQuery.of(context);
    // 以 14 為基準取得系統目前的有效倍率（含 Android 的非線性字級）。
    final system = media.textScaler.scale(14) / 14;
    return MediaQuery(
      data: media.copyWith(
        textScaler: TextScaler.linear(
          system * AccessibilitySettings.largeTextFactor,
        ),
      ),
      child: child,
    );
  }
}
