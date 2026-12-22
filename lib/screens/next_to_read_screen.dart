import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/utils/today_pick.dart';
import 'package:book_manager/widgets/book_cover_image.dart';
import 'package:book_manager/widgets/next_to_read.dart';
import 'package:book_manager/widgets/readable_width.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 「次に読む」の一覧画面（長押しして動かすと並べ替えられる）
class NextToReadScreen extends ConsumerWidget {
  const NextToReadScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final books = ref.watch(nextToReadProvider);
    final hasTsundoku = todayPickCandidates(
      ref.watch(booksProvider).valueOrNull ?? const [],
    ).isNotEmpty;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.nextToRead),
        actions: [
          if (hasTsundoku)
            TextButton.icon(
              onPressed: () => unawaited(showTodayPickDialog(context)),
              icon: const Icon(Icons.casino_outlined, size: 18),
              label: const Text(AppStrings.todayPick),
            ),
        ],
      ),
      body: books.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.bookmarks_outlined,
                      size: 64,
                      color: theme.colorScheme.outlineVariant,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppStrings.nextToReadEmpty,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppStrings.nextToReadEmptyGuide,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.outline,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : ReadableWidth(
              builder: (context, margin) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: margin + const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Text(
                      AppStrings.nextToReadReorderHint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ReorderableListView.builder(
                      padding: margin + const EdgeInsets.only(bottom: 24),
                      itemCount: books.length,
                      // newIndex は、動かした本を取り除いたあとの位置
                      onReorderItem: (oldIndex, newIndex) {
                        final reordered = [...books];
                        reordered.insert(
                          newIndex,
                          reordered.removeAt(oldIndex),
                        );
                        unawaited(
                          ref
                              .read(booksProvider.notifier)
                              .reorderNextToRead(reordered),
                        );
                      },
                      itemBuilder: (context, index) => _NextToReadTile(
                        key: ValueKey(books[index].id),
                        book: books[index],
                        order: index + 1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _NextToReadTile extends ConsumerWidget {
  const _NextToReadTile({super.key, required this.book, required this.order});

  final Book book;
  final int order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '$order',
              style: theme.textTheme.titleMedium?.copyWith(
                color: order == 1
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 40,
            height: 60,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: BookCoverImage(book: book, iconSize: 20),
            ),
          ),
        ],
      ),
      title: Text(book.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          if (book.author.trim().isNotEmpty) book.author,
          book.status.displayName,
        ].join('・'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: IconButton(
        tooltip: AppStrings.removeFromNextToReadTooltip,
        icon: const Icon(Icons.bookmark_remove_outlined),
        onPressed: () =>
            unawaited(ref.read(booksProvider.notifier).toggleNextToRead(book)),
      ),
      onTap: () => unawaited(openBookDetail(context, book.id)),
    );
  }
}
