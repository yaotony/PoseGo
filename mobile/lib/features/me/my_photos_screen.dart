import 'package:flutter/material.dart';

import '../../app/screen_keys.dart';
import '../../app/theme/posego_tokens.dart';
import '../../core/di/app_services.dart';
import '../../l10n/app_localizations.dart';
import 'me_dialogs.dart';
import 'me_screen.dart';

/// 我的照片（#93）：本機照片張數與清除。照片本體在相簿或 App 私有目錄，這裡不列縮圖。
class MyPhotosScreen extends StatefulWidget {
  const MyPhotosScreen({super.key});

  @override
  State<MyPhotosScreen> createState() => _MyPhotosScreenState();
}

class _MyPhotosScreenState extends State<MyPhotosScreen> {
  int? _count;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _refresh();
  }

  Future<void> _refresh() async {
    int count;
    try {
      count = await AppServicesScope.of(context).photoStore.count();
    } catch (_) {
      count = 0;
    }
    if (mounted) setState(() => _count = count);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final services = AppServicesScope.of(context);
    final count = _count;
    return Scaffold(
      key: ScreenKeys.myPhotos,
      appBar: AppBar(title: Text(l10n.myPhotosTitle)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: PoseGoSpace.md),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: PoseGoSpace.gutter),
            child: Text(
              l10n.myPhotosBody,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          const SizedBox(height: PoseGoSpace.md),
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
            enabled: count != null && count > 0,
            onTap: () async {
              if (await MeDialogs.clearPhotos(
                context,
                services,
                count: count ?? 0,
              )) {
                await _refresh();
              }
            },
          ),
        ],
      ),
    );
  }
}
