import 'package:flutter/material.dart';

import '../../app/screen_keys.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';

/// 會員頁佔位（#93）；正式畫面由 #96 取代。
class MembershipPlaceholderScreen extends StatelessWidget {
  const MembershipPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      key: ScreenKeys.membership,
      appBar: AppBar(),
      body: EmptyState(
        icon: Icons.workspace_premium_outlined,
        title: l10n.membershipComingSoon,
        body: '',
      ),
    );
  }
}
