import 'dart:io';

import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/cover_image_provider.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// 本の表紙の画像（表紙が無い・読み込めないときは仮の画像）
///
/// 撮った・選んだ表紙の写真があればそれを、無ければ表紙の URL の画像を出す。
/// 本棚のカード・読書カレンダーなどで同じ見た目にするため、ここにまとめる。
class BookCoverImage extends StatelessWidget {
  const BookCoverImage({super.key, required this.book, this.iconSize = 48});

  final Book book;

  /// 仮の画像の本のアイコンの大きさ
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return BookCoverPicture(
      book: book,
      fit: BoxFit.cover,
      placeholder: (context) => _placeholder(context),
    );
  }

  Widget _placeholder(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colorScheme.surfaceContainerHighest,
      child: SizedBox.expand(
        child: Center(
          child: Icon(
            Icons.menu_book,
            size: iconSize,
            color: colorScheme.outline,
          ),
        ),
      ),
    );
  }
}

/// 表紙の写真か表紙の URL の画像（どちらも無い・読み込めないときは [placeholder]）
class BookCoverPicture extends StatelessWidget {
  const BookCoverPicture({
    super.key,
    required this.book,
    required this.fit,
    required this.placeholder,
  });

  final Book book;
  final BoxFit fit;
  final WidgetBuilder placeholder;

  @override
  Widget build(BuildContext context) {
    final coverImage = book.coverImage;
    if (coverImage != null && coverImage.isNotEmpty) {
      return CoverPhotoFile(
        fileName: coverImage,
        fit: fit,
        // 写真のファイルが無いとき（復元で写真が無かったなど）は URL の画像にする
        fallback: _networkOrPlaceholder,
      );
    }
    return _networkOrPlaceholder(context);
  }

  Widget _networkOrPlaceholder(BuildContext context) {
    final coverUrl = book.coverUrl;
    if (coverUrl != null && coverUrl.isNotEmpty) {
      return Image.network(
        coverUrl,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (context, error, stackTrace) => placeholder(context),
      );
    }
    return placeholder(context);
  }
}

/// アプリのフォルダに置いた表紙の写真（読み込めないときは [fallback]）
class CoverPhotoFile extends ConsumerWidget {
  const CoverPhotoFile({
    super.key,
    required this.fileName,
    required this.fit,
    required this.fallback,
  });

  final String fileName;
  final BoxFit fit;
  final WidgetBuilder fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final directory = ref.watch(coverImageDirectoryProvider).valueOrNull;
    if (directory == null) {
      return fallback(context);
    }
    return CoverPhotoImage(
      file: File(p.join(directory.path, p.basename(fileName))),
      fit: fit,
      fallback: fallback,
    );
  }
}

/// 表紙の写真のファイルを出す（読み込めないときは [fallback]）
class CoverPhotoImage extends StatelessWidget {
  const CoverPhotoImage({
    super.key,
    required this.file,
    required this.fit,
    required this.fallback,
  });

  final File file;
  final BoxFit fit;
  final WidgetBuilder fallback;

  @override
  Widget build(BuildContext context) {
    return Image.file(
      file,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (context, error, stackTrace) => fallback(context),
    );
  }
}
