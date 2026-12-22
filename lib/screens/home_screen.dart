import 'dart:async';
import 'dart:math' as math;

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/shelf_entry.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/purchase_info_provider.dart';
import 'package:book_manager/providers/shelf_settings_provider.dart';
import 'package:book_manager/providers/statistics_provider.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/screens/book_detail_screen.dart';
import 'package:book_manager/screens/book_form_screen.dart';
import 'package:book_manager/screens/series_screen.dart';
import 'package:book_manager/utils/breakpoints.dart';
import 'package:book_manager/utils/currency_formatter.dart';
import 'package:book_manager/utils/reading_status_color.dart';
import 'package:book_manager/utils/shelf_layout_display.dart';
import 'package:book_manager/utils/tsundoku_stats.dart';
import 'package:book_manager/widgets/book_card.dart';
import 'package:book_manager/widgets/next_to_read.dart';
import 'package:book_manager/widgets/read_today.dart';
import 'package:book_manager/widgets/shelf_grid_delegate.dart';
import 'package:book_manager/widgets/shelf_items.dart';
import 'package:book_manager/widgets/sort_button.dart';
import 'package:book_manager/widgets/status_filter.dart';
import 'package:book_manager/widgets/tag_filter.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// ホーム画面（本一覧）
class HomeScreen extends HookConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final searchController = useTextEditingController(
      text: ref.read(searchQueryProvider),
    );
    final filteredBooks = ref.watch(filteredBooksProvider);
    final shelfEntries = ref.watch(shelfEntriesProvider);
    final selectedStatus = ref.watch(selectedStatusFilterProvider);
    final layout = ref.watch(shelfLayoutProvider);

    // 広い画面で、本棚の横に詳細を出している本
    final selectedBookId = useState<String?>(null);

    return LayoutBuilder(
      builder: (context, constraints) {
        final showsDetail = constraints.maxWidth >= Breakpoints.twoPane;
        void openBook(String bookId) {
          if (showsDetail) {
            selectedBookId.value = bookId;
          } else {
            unawaited(openBookDetail(context, bookId));
          }
        }

        return Row(
          children: [
            // 詳細の有無が変わっても、本棚の状態（検索文字・スクロール位置）を保つ
            Expanded(
              key: const ValueKey('bookshelf'),
              flex: 3,
              child: Scaffold(
                appBar: AppBar(
                  title: const Text(AppStrings.appTitle),
                  centerTitle: true,
                  actions: const [ShelfDisplayMenu()],
                ),
                floatingActionButton: FloatingActionButton(
                  // タブの画面はほかのタブと同時に存在するため、FAB ごとに別のタグにする
                  heroTag: 'add_book',
                  tooltip: AppStrings.addBook,
                  onPressed: () => unawaited(
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) => const BookFormScreen(),
                      ),
                    ),
                  ),
                  child: const Icon(Icons.add),
                ),
                body: Column(
                  children: [
                    // 検索バー・タグの絞り込み・並び替え
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: searchController,
                              decoration: InputDecoration(
                                hintText: AppStrings.searchHint,
                                prefixIcon: const Icon(Icons.search),
                                suffixIcon:
                                    ValueListenableBuilder<TextEditingValue>(
                                      valueListenable: searchController,
                                      builder: (context, value, _) {
                                        if (value.text.isEmpty) {
                                          return const SizedBox.shrink();
                                        }
                                        return IconButton(
                                          icon: const Icon(Icons.clear),
                                          onPressed: () {
                                            searchController.clear();
                                            ref
                                                    .read(
                                                      searchQueryProvider
                                                          .notifier,
                                                    )
                                                    .state =
                                                '';
                                          },
                                        );
                                      },
                                    ),
                                // 消すボタンが無いときは、その分の幅を空けない
                                suffixIconConstraints: const BoxConstraints(),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                contentPadding: EdgeInsets.zero,
                              ),
                              onChanged: (value) {
                                ref.read(searchQueryProvider.notifier).state =
                                    value;
                              },
                            ),
                          ),
                          const TagFilterButton(),
                          const SortButton(),
                        ],
                      ),
                    ),
                    // ステータスフィルター（広くて全て収まるときも、左にそろえる）
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: StatusFilter(),
                    ),
                    // 使用中のタグ（タグで絞り込んでいるときのみ）
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: TagFilter(),
                    ),
                    // 積読のまとめ（ステータスで絞り込んでいないとき。タップで積読に絞り込む）
                    if (selectedStatus == null) const TsundokuSummaryBar(),
                    // 選択中のステータスの冊数と合計金額（ステータスで絞り込み中のみ）
                    if (selectedStatus != null)
                      filteredBooks.maybeWhen(
                        data: (books) => books.isEmpty
                            ? const SizedBox.shrink()
                            : StatusPriceSummary(
                                status: selectedStatus,
                                books: books,
                              ),
                        orElse: () => const SizedBox.shrink(),
                      ),
                    // 本の一覧
                    Expanded(
                      child: shelfEntries.when(
                        data: (entries) {
                          if (entries.isEmpty) {
                            final hasQuery = ref
                                .read(searchQueryProvider)
                                .trim()
                                .isNotEmpty;
                            final hasStatusFilter =
                                ref.read(selectedStatusFilterProvider) != null;
                            final hasFavoriteFilter = ref.read(
                              favoriteOnlyFilterProvider,
                            );
                            final hasTagFilter =
                                ref.read(selectedTagFilterProvider) != null;
                            if (hasQuery ||
                                hasStatusFilter ||
                                hasFavoriteFilter ||
                                hasTagFilter) {
                              return _buildNoResultsState(context);
                            }
                            return _buildEmptyState(context);
                          }
                          // 絞り込み・検索をしていないときだけ、本の上に連続読書日数と「次に読む」の列を出す
                          final isFiltered =
                              ref.read(searchQueryProvider).trim().isNotEmpty ||
                              selectedStatus != null ||
                              ref.read(favoriteOnlyFilterProvider) ||
                              ref.read(selectedTagFilterProvider) != null;
                          return _buildShelf(
                            context,
                            ref,
                            entries,
                            layout,
                            onOpenBook: openBook,
                            header: isFiltered
                                ? null
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      const ReadTodayBar(),
                                      NextToReadShelf(onOpenBook: openBook),
                                    ],
                                  ),
                          );
                        },
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (error, stackTrace) => Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.error_outline,
                                size: 48,
                                color: Theme.of(context).colorScheme.error,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                AppStrings.errorOccurred,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                error.toString(),
                                style: Theme.of(context).textTheme.bodySmall,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (showsDetail) ...[
              const VerticalDivider(width: 1),
              Expanded(
                flex: 2,
                child: _DetailPane(bookId: selectedBookId.value),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.library_books_outlined,
            size: 80,
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          const SizedBox(height: 16),
          Text(
            AppStrings.emptyBookshelf,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            AppStrings.emptyBookshelfGuide,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: Theme.of(context).colorScheme.outline),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResultsState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off,
            size: 80,
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          const SizedBox(height: 16),
          Text(
            AppStrings.noSearchResults,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShelf(
    BuildContext context,
    WidgetRef ref,
    List<ShelfEntry> entries,
    ShelfLayout layout, {
    required void Function(String bookId) onOpenBook,
    Widget? header,
  }) {
    // 追加ボタンと最後の本が重ならないよう下に余白を取る
    const bottomPadding = 88.0;
    Widget item(int index) {
      final entry = entries[index];
      switch (entry) {
        case ShelfBookEntry(:final book):
          void open() => onOpenBook(book.id);
          void toggleFavorite() =>
              unawaited(ref.read(booksProvider.notifier).toggleFavorite(book));
          return switch (layout) {
            ShelfLayout.largeGrid => BookCard(
              book: book,
              onTap: open,
              onFavoriteToggle: toggleFavorite,
            ),
            ShelfLayout.smallGrid => CompactBookCard(book: book, onTap: open),
            ShelfLayout.list => BookListTile(
              book: book,
              onTap: open,
              onFavoriteToggle: toggleFavorite,
            ),
          };
        case ShelfSeriesEntry():
          void open() => unawaited(_navigateToSeries(context, entry.seriesKey));
          return switch (layout) {
            ShelfLayout.largeGrid => SeriesCard(series: entry, onTap: open),
            ShelfLayout.smallGrid => CompactSeriesCard(
              series: entry,
              onTap: open,
            ),
            ShelfLayout.list => SeriesListTile(series: entry, onTap: open),
          };
      }
    }

    // 連続読書日数と「次に読む」の列は、本と一緒にスクロールさせる
    final headerSlivers = [
      if (header != null) SliverToBoxAdapter(child: header),
    ];
    switch (layout) {
      case ShelfLayout.list:
        return CustomScrollView(
          slivers: [
            ...headerSlivers,
            SliverPadding(
              padding: const EdgeInsets.only(top: 8, bottom: bottomPadding),
              // 広いときは段組みにする（高さは本ごとに違うので、1行ずつ並べる）
              sliver: SliverLayoutBuilder(
                builder: (context, constraints) {
                  final columns = math.max(
                    1,
                    constraints.crossAxisExtent ~/ Breakpoints.listColumnWidth,
                  );
                  return SliverList.separated(
                    itemCount: (entries.length / columns).ceil(),
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1, indent: 76),
                    itemBuilder: (context, row) => columns == 1
                        ? item(row)
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (var column = 0; column < columns; column++)
                                Expanded(
                                  child: row * columns + column < entries.length
                                      ? item(row * columns + column)
                                      : const SizedBox.shrink(),
                                ),
                            ],
                          ),
                  );
                },
              ),
            ),
          ],
        );
      case ShelfLayout.largeGrid:
      case ShelfLayout.smallGrid:
        final isLarge = layout == ShelfLayout.largeGrid;
        final gridDelegate = isLarge
            // 大きく: スマホで2列。広いときは、カードが大きくなりすぎないよう列を増やす
            ? const ShelfCardGridDelegate(
                maxCrossAxisExtent: 220,
                childAspectRatio: 0.65,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                minMainAxisExtent: 244,
              )
            // 小さく: 幅に合わせて3列以上（スマホで3〜4列）
            : const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 120,
                childAspectRatio: 0.52,
                crossAxisSpacing: 8,
                mainAxisSpacing: 12,
              );
        return CustomScrollView(
          slivers: [
            ...headerSlivers,
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, bottomPadding),
              sliver: SliverGrid.builder(
                gridDelegate: gridDelegate,
                itemCount: entries.length,
                itemBuilder: (context, index) => item(index),
              ),
            ),
          ],
        );
    }
  }

  Future<void> _navigateToSeries(BuildContext context, String seriesKey) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => SeriesScreen(seriesKey: seriesKey),
      ),
    );
  }
}

/// 広い画面で、本棚の右に出す本の詳細
class _DetailPane extends ConsumerWidget {
  const _DetailPane({required this.bookId});

  final String? bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookId = this.bookId;
    // 削除した本などは、選んでいないときと同じ表示に戻す
    final exists =
        ref
            .watch(booksProvider)
            .valueOrNull
            ?.any((book) => book.id == bookId) ??
        false;
    if (bookId != null && exists) {
      return BookDetailScreen(
        // 本を選び直したら、スクロール位置などを最初に戻す
        key: ValueKey(bookId),
        bookId: bookId,
        isPane: true,
      );
    }
    final theme = Theme.of(context);
    return ColoredBox(
      color: theme.colorScheme.surface,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.menu_book,
              size: 64,
              color: theme.colorScheme.outlineVariant,
            ),
            const SizedBox(height: 16),
            Text(
              AppStrings.selectBookToShowDetail,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// メニューで「シリーズをまとめて表示」を選んだことを表す値
const _groupSeriesToggle = Object();

/// 本棚の表示方法とシリーズのまとめを切り替えるメニュー（AppBar に置く）
class ShelfDisplayMenu extends ConsumerWidget {
  const ShelfDisplayMenu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(shelfLayoutProvider);
    final groupSeries = ref.watch(groupSeriesProvider);
    return PopupMenuButton<Object>(
      tooltip: AppStrings.shelfLayout,
      icon: Icon(layout.icon),
      onSelected: (value) {
        if (value is ShelfLayout) {
          unawaited(ref.read(shelfLayoutProvider.notifier).setLayout(value));
        } else {
          unawaited(
            ref
                .read(groupSeriesProvider.notifier)
                .setEnabled(enabled: !groupSeries),
          );
        }
      },
      itemBuilder: (context) => [
        for (final option in ShelfLayout.values)
          CheckedPopupMenuItem<Object>(
            value: option,
            checked: option == layout,
            child: Text(option.label),
          ),
        const PopupMenuDivider(),
        CheckedPopupMenuItem<Object>(
          value: _groupSeriesToggle,
          checked: groupSeries,
          child: const Text(AppStrings.groupSeries),
        ),
      ],
    );
  }
}

/// 本棚の上に出す積読のまとめ（例: 「積読 12冊・¥18,400」）。タップで積読に絞り込む
class TsundokuSummaryBar extends ConsumerWidget {
  const TsundokuSummaryBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(tsundokuStatsProvider).valueOrNull;
    if (stats == null || stats.count == 0) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final text = [
      AppStrings.tsundokuSummary(stats.count, formatYen(stats.totalAmount)),
      if (stats.unpricedCount > 0)
        AppStrings.tsundokuUnpriced(stats.unpricedCount),
    ].join('・');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Tooltip(
          message: AppStrings.showTsundokuOnly,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => ref.read(selectedStatusFilterProvider.notifier).state =
                ReadingStatus.tsundoku,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.layers_outlined,
                    size: 18,
                    color: ReadingStatus.tsundoku.color,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      text,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ステータスごとの冊数と合計金額のサマリー
///
/// 金額は購入情報の支払額（無ければ本の価格）で数える（積読のまとめと同じ）。
class StatusPriceSummary extends ConsumerWidget {
  const StatusPriceSummary({
    super.key,
    required this.status,
    required this.books,
  });

  final ReadingStatus status;
  final List<Book> books;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final purchases = ref.watch(allPurchaseInfosProvider).valueOrNull ?? {};
    // 金額の分からない本は合計から除外する
    final prices = [
      for (final book in books)
        bookAmount(book, purchases[book.id] ?? const []),
    ].whereType<int>();
    final total = prices.fold(0, (sum, price) => sum + price);
    final unpricedCount = books.length - prices.length;
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.statusPriceSummary(
                status.displayName,
                books.length,
                formatYen(total),
              ),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.onSecondaryContainer,
              ),
            ),
            if (unpricedCount > 0)
              Text(
                AppStrings.unpricedBooksNote(unpricedCount),
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colorScheme.onSecondaryContainer),
              ),
          ],
        ),
      ),
    );
  }
}
