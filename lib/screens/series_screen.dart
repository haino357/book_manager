import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/shelf_entry.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/screens/book_detail_screen.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/widgets/readable_width.dart';
import 'package:book_manager/widgets/series_tags_sheet.dart';
import 'package:book_manager/widgets/shelf_items.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('SeriesScreen');

/// シリーズの画面（同じシリーズの本を巻数順に一覧する）
class SeriesScreen extends ConsumerWidget {
  const SeriesScreen({super.key, required this.seriesKey});

  /// シリーズのキー（Book.seriesKey）
  final String seriesKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final booksAsync = ref.watch(seriesBooksProvider(seriesKey));
    final books = booksAsync.valueOrNull ?? const [];
    final series = books.isEmpty
        ? null
        : ShelfSeriesEntry(seriesKey: seriesKey, books: books);

    return Scaffold(
      appBar: AppBar(
        title: Text(series?.title ?? AppStrings.seriesLabel),
        centerTitle: true,
        actions: [
          if (series != null)
            IconButton(
              icon: const Icon(Icons.sell_outlined),
              tooltip: AppStrings.editTags,
              onPressed: () => unawaited(_editTags(context, ref, series)),
            ),
        ],
      ),
      body: booksAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) =>
            Center(child: Text(AppStrings.errorOccurredWithDetail(error))),
        data: (_) {
          if (series == null) {
            // シリーズ名を変えたり本を削除したりして、本が無くなったとき
            return Center(
              child: Text(
                AppStrings.seriesEmpty,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            );
          }
          return ReadableWidth(
            builder: (context, margin) => ListView(
              padding: margin + const EdgeInsets.only(bottom: 24),
              children: [
                _SeriesHeader(series: series),
                const Divider(height: 1),
                for (final book in series.books)
                  BookListTile(
                    key: ValueKey(book.id),
                    book: book,
                    showVolume: true,
                    onTap: () => unawaited(
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (context) =>
                              BookDetailScreen(bookId: book.id),
                        ),
                      ),
                    ),
                    onFavoriteToggle: () => unawaited(
                      ref.read(booksProvider.notifier).toggleFavorite(book),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// シリーズの全巻のタグをまとめて付け外しする
Future<void> _editTags(
  BuildContext context,
  WidgetRef ref,
  ShelfSeriesEntry series,
) async {
  final bookIds = [for (final book in series.books) book.id];
  final changes = await showSeriesTagsSheet(context, bookIds: bookIds);
  if (changes == null || changes.isEmpty) {
    return;
  }
  try {
    await ref
        .read(tagsProvider.notifier)
        .updateTagsOfBooks(
          bookIds: bookIds,
          add: changes.add,
          remove: changes.remove,
        );
  } on Object catch (e, stackTrace) {
    _log.error('シリーズのタグの更新に失敗', e, stackTrace);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.seriesTagsUpdateError)),
      );
    }
    return;
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppStrings.seriesTagsUpdated(bookIds.length))),
    );
  }
}

/// シリーズの表紙と、冊数・読み進み
class _SeriesHeader extends StatelessWidget {
  const _SeriesHeader({required this.series});

  final ShelfSeriesEntry series;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = seriesProgressText(series);
    final author = series.books.first.author;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            height: 116,
            child: SeriesCover(series: series, iconSize: 32, showCount: false),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  series.title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (author.isNotEmpty)
                  Text(
                    author,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  progress == null
                      ? AppStrings.seriesBookCount(series.books.length)
                      : '${AppStrings.seriesBookCount(series.books.length)}・$progress',
                  style: theme.textTheme.bodyLarge,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
