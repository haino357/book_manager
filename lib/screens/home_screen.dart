import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/screens/book_detail_screen.dart';
import 'package:book_manager/screens/book_form_screen.dart';
import 'package:book_manager/utils/currency_formatter.dart';
import 'package:book_manager/widgets/book_card.dart';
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
    final selectedStatus = ref.watch(selectedStatusFilterProvider);

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.appTitle), centerTitle: true),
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
          // 検索バーと並び替え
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
                      suffixIcon: ValueListenableBuilder<TextEditingValue>(
                        valueListenable: searchController,
                        builder: (context, value, _) {
                          if (value.text.isEmpty) {
                            return const SizedBox.shrink();
                          }
                          return IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              searchController.clear();
                              ref.read(searchQueryProvider.notifier).state = '';
                            },
                          );
                        },
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      contentPadding: EdgeInsets.zero,
                    ),
                    onChanged: (value) {
                      ref.read(searchQueryProvider.notifier).state = value;
                    },
                  ),
                ),
                const SortButton(),
              ],
            ),
          ),
          // ステータスフィルター
          const StatusFilter(),
          // タグフィルター（タグがあるときのみ）
          const TagFilter(),
          // 選択中のステータスの冊数と合計金額（ステータスで絞り込み中のみ）
          if (selectedStatus != null)
            filteredBooks.maybeWhen(
              data: (books) => books.isEmpty
                  ? const SizedBox.shrink()
                  : StatusPriceSummary(status: selectedStatus, books: books),
              orElse: () => const SizedBox.shrink(),
            ),
          // 本の一覧
          Expanded(
            child: filteredBooks.when(
              data: (books) {
                if (books.isEmpty) {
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
                return _buildBookGrid(context, ref, books);
              },
              loading: () => const Center(child: CircularProgressIndicator()),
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

  Widget _buildBookGrid(BuildContext context, WidgetRef ref, List<Book> books) {
    return GridView.builder(
      // 追加ボタンと最後の本が重ならないよう下に余白を取る
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.65,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: books.length,
      itemBuilder: (context, index) {
        final book = books[index];
        return BookCard(
          book: book,
          onTap: () => _navigateToDetail(context, book.id),
          onFavoriteToggle: () =>
              unawaited(ref.read(booksProvider.notifier).toggleFavorite(book)),
        );
      },
    );
  }

  Future<void> _navigateToDetail(BuildContext context, String bookId) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => BookDetailScreen(bookId: bookId)),
    );
  }
}

/// ステータスごとの冊数と合計金額のサマリー
class StatusPriceSummary extends StatelessWidget {
  const StatusPriceSummary({
    super.key,
    required this.status,
    required this.books,
  });

  final ReadingStatus status;
  final List<Book> books;

  @override
  Widget build(BuildContext context) {
    // 価格未入力の本は合計から除外する
    final prices = books.map((b) => b.price).whereType<int>();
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
