import 'package:flutter/material.dart';

import '../../app/screen_keys.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';

/// 姿勢詳情：目前沒有內容，只顯示空狀態與姿勢編號。
class PoseDetailScreen extends StatelessWidget {
  const PoseDetailScreen({super.key, required this.poseId});

  final String poseId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      key: ScreenKeys.poseDetail,
      appBar: AppBar(title: Text(l10n.poseDetailTitle)),
      body: EmptyState(
        icon: Icons.accessibility_new,
        title: l10n.poseDetailEmptyTitle,
        body: l10n.poseDetailEmptyBody(poseId),
      ),
    );
  }
}
