import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/widgets/book_cover_image.dart';
import 'package:book_manager/widgets/next_to_read.dart';
import 'package:material_ui/material_ui.dart';

/// 読書中の本の表紙と進み具合を横に並べる（統計の「ステータス別内訳」用）
///
/// 最近更新した本から並べ、入りきらないときは横にスクロールする。
/// [books] に読書中の本が無ければ何も出さない。
class ReadingBooksRow extends StatelessWidget {
  const ReadingBooksRow({super.key, required this.books});

  /// 全ての本（読書中の本だけを選んで出す）
  final List<Book> books;

  @override
  Widget build(BuildContext context) {
    final reading =
        books.where((book) => book.status == ReadingStatus.reading).toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    if (reading.isEmpty) {
      return const SizedBox.shrink();
    }
    final average = _averagePercent(reading);
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        if (average != null)
          Text(
            AppStrings.averageReadingProgress(average),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [for (final book in reading) _ReadingCover(book: book)],
          ),
        ),
      ],
    );
  }

  /// 進み具合の平均（総ページ数が分かる本だけで計算する。1冊も無ければ null）
  static int? _averagePercent(List<Book> books) {
    final percents = [for (final book in books) ?book.readingProgressPercent];
    if (percents.isEmpty) {
      return null;
    }
    return (percents.reduce((a, b) => a + b) / percents.length).round();
  }
}

/// 表紙と、その下のタイトル・進み具合（押すと本の詳細を開く）
class _ReadingCover extends StatelessWidget {
  const _ReadingCover({required this.book});

  final Book book;

  static const _width = 56.0;
  static const _height = 84.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final percent = book.readingProgressPercent;
    return Semantics(
      label: AppStrings.readingCoverSemantics(book.title, percent),
      button: true,
      excludeSemantics: true,
      child: Tooltip(
        message: book.title,
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => unawaited(openBookDetail(context, book.id)),
          child: SizedBox(
            width: _width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _width,
                  height: _height,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: BookCoverImage(book: book, iconSize: 24),
                  ),
                ),
                const SizedBox(height: 4),
                // 表紙の無い本も見分けられるよう、タイトルを1行で出す
                Text(
                  book.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall,
                ),
                if (percent != null)
                  Text(
                    AppStrings.readingProgressPercent(percent),
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
