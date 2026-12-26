import 'package:flutter/material.dart';

import '../../app/screen_keys.dart';
import '../../core/di/app_services.dart';
import '../../l10n/app_localizations.dart';
import 'me_dialogs.dart';
import 'me_screen.dart';

/// 帳號頁元件的 key，測試用。
abstract final class AccountKeys {
  static const signOut = Key('account.signOut');
}

/// 帳號（#93）：登出與刪除帳號。登入在登入畫面（#95）。
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final services = AppServicesScope.of(context);
    return Scaffold(
      key: ScreenKeys.account,
      appBar: AppBar(title: Text(l10n.accountTitle)),
      body: ListenableBuilder(
        listenable: services.auth,
        builder: (context, _) => ListView(
          children: [
            ListTile(
              key: AccountKeys.signOut,
              leading: const Icon(Icons.logout),
              title: Text(l10n.accountSignOut),
              subtitle: Text(l10n.accountSignOutValue),
              enabled: services.auth.isSignedIn,
              onTap: () {
                services.auth.signOut();
                services.accountProfile.clear();
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(content: Text(l10n.accountSignedOut)),
                  );
                Navigator.of(context).pop();
              },
            ),
            ListTile(
              key: MeScreenKeys.deleteAccount,
              leading: Icon(
                Icons.person_remove_outlined,
                color: Theme.of(context).colorScheme.error,
              ),
              title: Text(
                l10n.meDeleteAccount,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              subtitle: Text(
                services.account.deletesServerAccount
                    ? l10n.meDeleteAccountValue
                    : l10n.meDeleteAccountLocalValue,
              ),
              onTap: () => MeDialogs.deleteAccount(context, services),
            ),
          ],
        ),
      ),
    );
  }
}
