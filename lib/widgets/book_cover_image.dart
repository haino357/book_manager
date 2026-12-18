import 'package:book_manager/models/book.dart';
import 'package:material_ui/material_ui.dart';

/// 本の表紙の画像（表紙が無い・読み込めないときは仮の画像）
///
/// 本棚のカード・読書カレンダーなどで同じ見た目にするため、ここにまとめる。
class BookCoverImage extends StatelessWidget {
  const BookCoverImage({super.key, required this.book, this.iconSize = 48});

  final Book book;

  /// 仮の画像の本のアイコンの大きさ
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final coverUrl = book.coverUrl;
    if (coverUrl != null && coverUrl.isNotEmpty) {
      return Image.network(
        coverUrl,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (context, error, stackTrace) => _placeholder(context),
      );
    }
    return _placeholder(context);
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
