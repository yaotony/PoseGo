import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/screen_keys.dart';
import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../app/theme/posego_typography.dart';
import '../../core/camera/camera_service.dart';
import '../../core/capture/gallery_access.dart';
import '../../core/di/app_services.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/sticker_card.dart';

/// 檢視連拍頁元件的 key，測試用。
abstract final class CaptureReviewKeys {
  static const pages = Key('review.pages');
  static const pageIndicator = Key('review.pageIndicator');
  static const save = Key('review.save');
  static const delete = Key('review.delete');
  static const done = Key('review.done');
  static const empty = Key('review.empty');
  static const deleteConfirm = Key('review.deleteConfirm');
  static const deleteCancel = Key('review.deleteCancel');
  static const rationaleContinue = Key('review.rationaleContinue');
  static const deniedOpenSettings = Key('review.deniedOpenSettings');
  static const deniedLater = Key('review.deniedLater');
}

/// 檢視連拍：左右瀏覽剛拍的照片（依拍攝順序），逐張存進系統相簿或刪除。
///
/// 照片都在 App 私有目錄，不會自動上傳。存進相簿前先說明用途再請求權限；被拒絕時
/// 說明照片仍保留在 App 裡，並提供前往系統設定。刪除一律先確認。
class CaptureReviewScreen extends StatefulWidget {
  const CaptureReviewScreen({super.key, required this.photos});

  final List<CapturedPhoto> photos;

  @override
  State<CaptureReviewScreen> createState() => _CaptureReviewScreenState();
}

class _CaptureReviewScreenState extends State<CaptureReviewScreen> {
  late final List<CapturedPhoto> _photos = [...widget.photos];
  final PageController _pageController = PageController();
  final Set<String> _saved = {};
  int _index = 0;
  bool _busy = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  CapturedPhoto get _current => _photos[_index];

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.home);
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    final photo = _current;
    final path = photo.filePath;
    if (path == null || _saved.contains(photo.id)) return;
    final l10n = AppLocalizations.of(context);
    final gallery = AppServicesScope.of(context).galleryAccess;
    setState(() => _busy = true);
    try {
      if (!await gallery.hasAccess()) {
        if (!mounted) return;
        // 先在 App 內說明用途，使用者同意才請求系統權限。
        if (!await _confirmRationale()) return;
        if (!await gallery.requestAccess()) {
          if (mounted) await _showDenied(gallery);
          return;
        }
      }
      await gallery.save(path);
      if (!mounted) return;
      setState(() => _saved.add(photo.id));
      _showMessage(l10n.reviewSavedMessage);
    } on GallerySaveException catch (e) {
      if (!mounted) return;
      switch (e.reason) {
        case GallerySaveFailure.denied:
          await _showDenied(gallery);
        case GallerySaveFailure.noSpace:
          _showMessage(l10n.gallerySaveNoSpace);
        case GallerySaveFailure.unknown:
          _showMessage(l10n.gallerySaveFailed);
      }
    } catch (_) {
      if (mounted) _showMessage(l10n.gallerySaveFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmRationale() async {
    final l10n = AppLocalizations.of(context);
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.galleryRationaleTitle),
        content: Text(l10n.galleryRationaleBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: CaptureReviewKeys.rationaleContinue,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.galleryRationaleContinue),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _showDenied(GalleryAccess gallery) async {
    final l10n = AppLocalizations.of(context);
    final openSettings = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.galleryDeniedTitle),
        content: Text(l10n.galleryDeniedBody),
        actions: [
          TextButton(
            key: CaptureReviewKeys.deniedLater,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.galleryLater),
          ),
          FilledButton(
            key: CaptureReviewKeys.deniedOpenSettings,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.galleryOpenSettings),
          ),
        ],
      ),
    );
    if (openSettings ?? false) await gallery.openSettings();
  }

  Future<void> _delete() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final store = AppServicesScope.of(context).photoStore;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.reviewDeleteTitle),
        content: Text(l10n.reviewDeleteBody),
        actions: [
          TextButton(
            key: CaptureReviewKeys.deleteCancel,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: CaptureReviewKeys.deleteConfirm,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.reviewDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final photo = _current;
    setState(() => _busy = true);
    try {
      await store.delete(photo);
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        _showMessage(l10n.captureFailed);
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _photos.removeWhere((p) => p.id == photo.id);
      _saved.remove(photo.id);
      if (_index >= _photos.length) _index = math.max(_photos.length - 1, 0);
    });
    if (_photos.isEmpty) {
      _close();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _pageController.hasClients) {
        _pageController.jumpToPage(_index);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      key: ScreenKeys.captureReview,
      appBar: AppBar(
        leading: IconButton(
          key: CaptureReviewKeys.done,
          tooltip: l10n.reviewDone,
          onPressed: _close,
          icon: const Icon(Icons.close_rounded),
        ),
        title: Text(l10n.reviewTitle),
      ),
      body: _photos.isEmpty ? _Empty(message: l10n.reviewEmpty) : _body(l10n),
    );
  }

  Widget _body(AppLocalizations l10n) {
    final p = context.palette;
    final saved = _saved.contains(_current.id);
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: PageView.builder(
              key: CaptureReviewKeys.pages,
              controller: _pageController,
              itemCount: _photos.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) => _PhotoPage(
                photo: _photos[i],
                semanticLabel: l10n.reviewPhotoSemantics(i + 1, _photos.length),
              ),
            ),
          ),
          const SizedBox(height: PoseGoSpace.md),
          Text(
            l10n.reviewPageOf(_index + 1, _photos.length),
            key: CaptureReviewKeys.pageIndicator,
            style: context.type.segment,
          ),
          const SizedBox(height: PoseGoSpace.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: PoseGoSpace.gutter),
            child: Text(
              l10n.reviewPrivateNotice,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: p.ink),
            ),
          ),
          const SizedBox(height: PoseGoSpace.lg),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              PoseGoSpace.gutter,
              0,
              PoseGoSpace.gutter,
              PoseGoSpace.lg,
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: CaptureReviewKeys.delete,
                    onPressed: _busy ? null : _delete,
                    icon: const Icon(Icons.delete_outline),
                    label: Text(l10n.reviewDelete),
                  ),
                ),
                const SizedBox(width: PoseGoSpace.md),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    key: CaptureReviewKeys.save,
                    onPressed: (_busy || saved) ? null : _save,
                    icon: Icon(
                      saved ? Icons.check_rounded : Icons.download_rounded,
                    ),
                    label: Text(saved ? l10n.reviewSaved : l10n.reviewSave),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      message,
      key: CaptureReviewKeys.empty,
      style: Theme.of(context).textTheme.titleMedium,
    ),
  );
}

/// 一張照片：白邊貼紙框住，檔案讀不到時顯示替代文字而不是丟錯。
class _PhotoPage extends StatelessWidget {
  const _PhotoPage({required this.photo, required this.semanticLabel});

  final CapturedPhoto photo;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final path = photo.filePath;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: PoseGoSpace.gutter,
        vertical: PoseGoSpace.sm,
      ),
      child: StickerCard(
        padding: const EdgeInsets.all(PoseGoSpace.sm),
        semanticLabel: semanticLabel,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(PoseGoRadius.photo),
          // 檔案不見了（被清除、被系統回收）直接顯示替代文字；解碼失敗由 errorBuilder 接手。
          child: path == null || !File(path).existsSync()
              ? _Broken(message: l10n.reviewImageError)
              : Image.file(
                  File(path),
                  fit: BoxFit.contain,
                  width: double.infinity,
                  height: double.infinity,
                  errorBuilder: (context, error, stack) =>
                      _Broken(message: l10n.reviewImageError),
                ),
        ),
      ),
    );
  }
}

class _Broken extends StatelessWidget {
  const _Broken({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ColoredBox(
      color: p.mutedSurface,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.broken_image_outlined, size: 40, color: p.ink),
            const SizedBox(height: PoseGoSpace.sm),
            Text(message, style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
      ),
    );
  }
}
