import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/random_provider.dart';
import 'package:book_manager/screens/book_detail_screen.dart';
import 'package:book_manager/screens/next_to_read_screen.dart';
import 'package:book_manager/utils/today_pick.dart';
import 'package:book_manager/widgets/book_cover_image.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 本棚の上に出す「次に読む」の列（表紙を横に並べる。先頭が次の1冊）
///
/// 「今日の1冊」のボタンと、一覧画面（並べ替え）へのボタンも置く。
/// 「次に読む」が空で積読も無ければ何も出さない。
class NextToReadShelf extends ConsumerWidget {
  const NextToReadShelf({super.key, this.onOpenBook});

  /// 表紙を押したとき（省略すると、詳細画面を開く）
  final void Function(String bookId)? onOpenBook;

  static const _coverWidth = 64.0;
  static const _coverHeight = 96.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final books = ref.watch(nextToReadProvider);
    final hasTsundoku = todayPickCandidates(
      ref.watch(booksProvider).valueOrNull ?? const [],
    ).isNotEmpty;
    if (books.isEmpty && !hasTsundoku) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.bookmarks_outlined,
                size: 20,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    AppStrings.nextToRead,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ),
              if (hasTsundoku)
                TextButton.icon(
                  onPressed: () => unawaited(showTodayPickDialog(context)),
                  icon: const Icon(Icons.casino_outlined, size: 18),
                  label: const Text(AppStrings.todayPick),
                ),
              TextButton(
                onPressed: () => unawaited(openNextToReadScreen(context)),
                child: const Text(AppStrings.showAllNextToRead),
              ),
            ],
          ),
          if (books.isEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 4),
              child: Text(
                AppStrings.nextToReadShelfGuide,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            SizedBox(
              // 表紙と、その下の1行のタイトル
              height: _coverHeight + 24,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(right: 8),
                itemCount: books.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (context, index) => _NextCover(
                  book: books[index],
                  order: index + 1,
                  width: _coverWidth,
                  height: _coverHeight,
                  onTap: () {
                    final open = onOpenBook;
                    if (open != null) {
                      open(books[index].id);
                    } else {
                      unawaited(openBookDetail(context, books[index].id));
                    }
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NextCover extends StatelessWidget {
  const _NextCover({
    required this.book,
    required this.order,
    required this.width,
    required this.height,
    required this.onTap,
  });

  final Book book;
  final int order;
  final double width;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Semantics(
      label: AppStrings.nextToReadCoverSemantics(book.title, order),
      button: true,
      excludeSemantics: true,
      child: Tooltip(
        message: book.title,
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: SizedBox(
            width: width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: width,
                  height: height,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: BookCoverImage(book: book, iconSize: 24),
                        ),
                      ),
                      // 先頭（次の1冊）にだけ印を付ける
                      if (order == 1)
                        Positioned(
                          left: 4,
                          top: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.primary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              AppStrings.nextToReadPosition(order),
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(color: colorScheme.onPrimary),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                // 表紙の無い本も見分けられるよう、タイトルを1行で出す
                Text(
                  book.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 本の詳細画面を開く
Future<void> openBookDetail(BuildContext context, String bookId) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => BookDetailScreen(bookId: bookId),
    ),
  );
}

/// 「次に読む」の一覧画面を開く
Future<void> openNextToReadScreen(BuildContext context) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (context) => const NextToReadScreen()),
  );
}

/// 「今日の1冊」を選んで出すダイアログを開く
Future<void> showTodayPickDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => const TodayPickDialog(),
  );
}

/// 積読から1冊をランダムに選んで出すダイアログ
///
/// 「これを読む」で読書中にし、「別の本」でもう一度選ぶ。
class TodayPickDialog extends HookConsumerWidget {
  const TodayPickDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final books = ref.watch(booksProvider).valueOrNull ?? const [];
    final random = ref.read(randomProvider);
    // 開いたときに1回だけ選ぶ（本の一覧を取り直しても、別の本に変わらないように）
    final firstPickId = useMemoized(() => pickTodayBook(books, random)?.id);
    final pickedId = useState(firstPickId);
    final picked = books.where((b) => b.id == pickedId.value).firstOrNull;
    final candidateCount = todayPickCandidates(books).length;
    final theme = Theme.of(context);

    Future<void> readThis(Book book) async {
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      await ref
          .read(booksProvider.notifier)
          .updateBookStatus(book.id, ReadingStatus.reading);
      messenger.showSnackBar(
        SnackBar(content: Text(AppStrings.startedReading(book.title))),
      );
    }

    return AlertDialog(
      title: const Text(AppStrings.todayPick),
      content: picked == null
          ? const Text(AppStrings.todayPickNoTsundoku)
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 100,
                  height: 150,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: BookCoverImage(book: picked, iconSize: 36),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  picked.title,
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                if (picked.author.trim().isNotEmpty)
                  Text(
                    picked.author,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                if (picked.nextOrder case final order?) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${AppStrings.nextToRead} '
                    '${AppStrings.nextToReadPosition(order)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ],
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(AppStrings.close),
        ),
        if (picked != null && candidateCount > 1)
          TextButton(
            onPressed: () => pickedId.value = pickTodayBook(
              books,
              random,
              previousId: picked.id,
            )?.id,
            child: const Text(AppStrings.todayPickAnother),
          ),
        if (picked != null)
          FilledButton(
            onPressed: () => unawaited(readThis(picked)),
            child: const Text(AppStrings.todayPickReadThis),
          ),
      ],
    );
  }
}
