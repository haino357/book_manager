import 'dart:io';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book_memo.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/widgets/memo_image_thumbnail.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

const _log = AppLogger('MemoImage');

/// メモの入力画面で付けている画像（保存済みのファイル名か、撮った・選んだ一時ファイル）
@immutable
class MemoImageDraft {
  /// すでに保存してある画像
  const MemoImageDraft.saved(String this.fileName) : tempPath = null;

  /// 撮った・選んだばかりの画像（保存するときにアプリのフォルダに写す）
  const MemoImageDraft.picked(String this.tempPath) : fileName = null;

  final String? fileName;
  final String? tempPath;

  /// 表示に使うファイル
  File fileIn(Directory directory) =>
      File(tempPath ?? p.join(directory.path, fileName));

  @override
  bool operator ==(Object other) =>
      other is MemoImageDraft &&
      other.fileName == fileName &&
      other.tempPath == tempPath;

  @override
  int get hashCode => Object.hash(fileName, tempPath);
}

/// メモに付ける画像の欄（撮る・選ぶ・外す・並べ替える）
class MemoImageEditor extends ConsumerWidget {
  const MemoImageEditor({
    super.key,
    required this.images,
    required this.onChanged,
  });

  final List<MemoImageDraft> images;
  final ValueChanged<List<MemoImageDraft>> onChanged;

  static const _thumbnailSize = 80.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final directory = ref.watch(memoImageDirectoryProvider).value;
    final remaining = BookMemo.maxImages - images.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.memoImagesCount(images.length, BookMemo.maxImages),
          style: theme.textTheme.titleMedium,
        ),
        if (images.isNotEmpty && directory != null) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: _thumbnailSize,
            child: ReorderableListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: images.length,
              onReorderItem: (oldIndex, newIndex) {
                final reordered = [...images];
                reordered.insert(newIndex, reordered.removeAt(oldIndex));
                onChanged(reordered);
              },
              itemBuilder: (context, index) {
                final image = images[index];
                return Padding(
                  // 同じ写真を2回選んでもキーが重ならないよう、1枚ごとのオブジェクトをキーにする
                  key: ObjectKey(image),
                  padding: const EdgeInsets.only(right: 8),
                  child: _Thumbnail(
                    file: image.fileIn(directory),
                    size: _thumbnailSize,
                    onRemove: () => onChanged([...images]..removeAt(index)),
                  ),
                );
              },
            ),
          ),
          if (images.length > 1) ...[
            const SizedBox(height: 8),
            Text(
              AppStrings.memoImageReorderHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: remaining > 0 ? () => _takePhoto(context, ref) : null,
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text(AppStrings.takePhoto),
            ),
            OutlinedButton.icon(
              onPressed: remaining > 0
                  ? () => _pickFromLibrary(context, ref, remaining)
                  : null,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text(AppStrings.pickPhotos),
            ),
          ],
        ),
        if (remaining <= 0) ...[
          const SizedBox(height: 4),
          Text(
            AppStrings.memoImageLimit(BookMemo.maxImages),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _takePhoto(BuildContext context, WidgetRef ref) async {
    try {
      final path = await ref.read(memoImagePickerProvider).takePhoto();
      if (path != null) {
        onChanged([...images, MemoImageDraft.picked(path)]);
      }
    } on PlatformException catch (e) {
      _log.warning('写真を撮れませんでした（${e.code}）', e);
      if (context.mounted) {
        _showError(
          context,
          e.code == 'camera_access_denied'
              ? AppStrings.cameraPermissionDenied
              : AppStrings.cameraUnavailable,
        );
      }
    }
  }

  Future<void> _pickFromLibrary(
    BuildContext context,
    WidgetRef ref,
    int limit,
  ) async {
    try {
      final paths = await ref
          .read(memoImagePickerProvider)
          .pickFromLibrary(limit: limit);
      if (paths.isNotEmpty) {
        onChanged([
          ...images,
          for (final path in paths.take(limit)) MemoImageDraft.picked(path),
        ]);
      }
    } on PlatformException catch (e) {
      _log.warning('写真を選べませんでした（${e.code}）', e);
      if (context.mounted) {
        _showError(context, AppStrings.memoImagePickFailed);
      }
    }
  }

  static void _showError(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }
}

/// 付けた画像1枚（右上の × で外す）
class _Thumbnail extends StatelessWidget {
  const _Thumbnail({
    required this.file,
    required this.size,
    required this.onRemove,
  });

  final File file;
  final double size;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: MemoImageFile(file: file, cacheWidth: (size * 3).round()),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: Material(
              // 写真の上に重ねるので、テーマに関係なく黒の半透明・白のアイコンにする
              color: Colors.black54,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onRemove,
                child: const Tooltip(
                  message: AppStrings.removeMemoImage,
                  child: Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.close, size: 16, color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
