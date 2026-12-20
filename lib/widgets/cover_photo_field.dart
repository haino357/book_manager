import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/image_draft.dart';
import 'package:book_manager/providers/cover_image_provider.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/widgets/book_cover_image.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('CoverPhoto');

/// 本の登録・編集画面の「表紙の写真」の欄（撮る・選ぶ・外す）
///
/// 撮った・選んだ写真は表紙の比率に切り抜いてから付ける。
class CoverPhotoField extends ConsumerWidget {
  const CoverPhotoField({
    super.key,
    required this.photo,
    required this.onChanged,
  });

  /// 付けている表紙の写真（無ければ null）
  final ImageDraft? photo;
  final ValueChanged<ImageDraft?> onChanged;

  /// 付けた写真の見本の大きさ（表紙の比率 2:3）
  static const _previewWidth = 80.0;
  static const _previewHeight = 120.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final current = photo;
    final directory = ref.watch(coverImageDirectoryProvider).valueOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppStrings.coverPhotoLabel, style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        Text(
          AppStrings.coverPhotoHint,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (current != null && directory != null) ...[
              SizedBox(
                width: _previewWidth,
                height: _previewHeight,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: CoverPhotoImage(
                    file: current.fileIn(directory),
                    fit: BoxFit.cover,
                    fallback: (context) => ColoredBox(
                      color: theme.colorScheme.surfaceContainerHighest,
                      child: Icon(
                        Icons.broken_image,
                        color: theme.colorScheme.outline,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _pick(context, ref, camera: true),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text(AppStrings.takeCoverPhoto),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _pick(context, ref, camera: false),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text(AppStrings.pickCoverPhoto),
                  ),
                  if (current != null)
                    TextButton.icon(
                      onPressed: () => onChanged(null),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text(AppStrings.removeCoverPhoto),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _pick(
    BuildContext context,
    WidgetRef ref, {
    required bool camera,
  }) async {
    final picker = ref.read(coverImagePickerProvider);
    try {
      final path = camera
          ? await picker.takePhoto()
          : await picker.pickFromLibrary();
      if (path != null) {
        onChanged(ImageDraft.picked(path));
      }
    } on PlatformException catch (e) {
      _log.warning('表紙の写真を付けられませんでした（${e.code}）', e);
      if (!context.mounted) {
        return;
      }
      final message = switch (e.code) {
        'camera_access_denied' => AppStrings.cameraPermissionDenied,
        _ when camera => AppStrings.cameraUnavailable,
        _ => AppStrings.memoImagePickFailed,
      };
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }
}
