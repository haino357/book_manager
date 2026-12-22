import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/book_memo.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/screens/book_form_screen.dart';
import 'package:book_manager/screens/memo_form_screen.dart';
import 'package:book_manager/screens/series_screen.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/utils/currency_formatter.dart';
import 'package:book_manager/utils/date_formatter.dart';
import 'package:book_manager/utils/series_guess.dart';
import 'package:book_manager/widgets/action_snack_bar.dart';
import 'package:book_manager/widgets/book_cover_image.dart';
import 'package:book_manager/widgets/book_tags_section.dart';
import 'package:book_manager/widgets/memo_image_thumbnail.dart';
import 'package:book_manager/widgets/memo_quote_view.dart';
import 'package:book_manager/widgets/purchase_info_section.dart';
import 'package:book_manager/widgets/read_today.dart';
import 'package:book_manager/widgets/readable_width.dart';
import 'package:book_manager/widgets/reading_progress.dart';
import 'package:book_manager/widgets/reading_status_selector.dart';
import 'package:book_manager/widgets/star_rating.dart';
import 'package:book_manager/widgets/text_edit_dialog.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('BookDetail');

/// アプリの外（ホーム画面のウィジェット・通知）のタップで、本の詳細画面を開く
void openBookDetailFromOutside(
  GlobalKey<NavigatorState> navigatorKey,
  String bookId,
) {
  final navigator = navigatorKey.currentState;
  if (navigator == null) {
    return;
  }
  // 何度タップしても詳細画面が重ならないよう、本棚に戻ってから開く
  navigator.popUntil((route) => route.isFirst);
  unawaited(
    navigator.push(
      MaterialPageRoute<void>(
        builder: (context) => BookDetailScreen(bookId: bookId),
      ),
    ),
  );
}

/// 本の詳細画面
class BookDetailScreen extends ConsumerWidget {
  const BookDetailScreen({
    super.key,
    required this.bookId,
    this.isPane = false,
  });
  final String bookId;

  /// 本棚の横に並べて出しているか（本を削除しても画面を閉じない）
  final bool isPane;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookAsync = ref.watch(bookByIdProvider(bookId));

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.bookDetail),
        centerTitle: true,
        actions: [
          if (bookAsync.valueOrNull case final book?)
            IconButton(
              onPressed: () => _toggleFavorite(ref, book),
              tooltip: book.isFavorite
                  ? AppStrings.removeFromFavorites
                  : AppStrings.addToFavorites,
              icon: Icon(
                book.isFavorite ? Icons.favorite : Icons.favorite_border,
                color: book.isFavorite ? Colors.pinkAccent : null,
              ),
            ),
          bookAsync.whenOrNull(
                data: (book) => book != null
                    ? PopupMenuButton<String>(
                        onSelected: (value) async {
                          if (value == 'edit') {
                            await _navigateToEdit(context, book);
                          } else if (value == 'delete') {
                            await _showDeleteDialog(context, ref, book);
                          }
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit),
                                SizedBox(width: 8),
                                Text(AppStrings.edit),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.delete,
                                  color: Theme.of(context).colorScheme.error,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  AppStrings.delete,
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : null,
              ) ??
              const SizedBox.shrink(),
        ],
      ),
      body: bookAsync.when(
        data: (book) {
          if (book == null) {
            return const Center(child: Text(AppStrings.bookNotFound));
          }
          return _buildContent(context, ref, book);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) =>
            Center(child: Text(AppStrings.errorWithDetail(error))),
      ),
    );
  }

  Widget _buildContent(BuildContext context, WidgetRef ref, Book book) {
    return ReadableWidth(
      builder: (context, margin) => SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 表紙画像
            _buildCoverImage(context, book),
            Padding(
              padding: margin + const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // タイトル
                  Text(
                    book.title,
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),

                  // 著者
                  if (book.author.isNotEmpty)
                    Text(
                      book.author,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  const SizedBox(height: 8),

                  // タグ
                  BookTagsSection(bookId: book.id),
                  const SizedBox(height: 8),

                  // 星評価（読了時のみ）
                  if (book.status == ReadingStatus.completed) ...[
                    Text(
                      AppStrings.rating,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    StarRating(
                      rating: book.rating,
                      onChanged: (value) => _updateRating(ref, book, value),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // ステータス変更
                  Text(
                    AppStrings.readingStatus,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  ReadingStatusSelector(
                    selected: book.status,
                    onChanged: (status) =>
                        unawaited(_updateStatus(ref, book.id, status)),
                  ),
                  const SizedBox(height: 16),

                  // 読書の進み具合（読書中のみ）
                  if (book.status == ReadingStatus.reading) ...[
                    ReadingProgressSection(
                      book: book,
                      onUpdatePage: () =>
                          unawaited(_editCurrentPage(context, ref, book)),
                    ),
                    ReadTodayButton(book: book),
                    const SizedBox(height: 16),
                  ],

                  // 購入したボタン（未購入のときのみ。積読に移す）
                  if (book.status == ReadingStatus.wishlist)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _markAsPurchased(context, ref, book),
                        icon: const Icon(Icons.shopping_bag_outlined),
                        label: const Text(AppStrings.markAsPurchased),
                      ),
                    ),

                  // 次に読むボタン（未購入・積読のときのみ）
                  if (book.status.isNotStarted) ...[
                    if (book.status == ReadingStatus.wishlist)
                      const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => unawaited(
                          ref
                              .read(booksProvider.notifier)
                              .toggleNextToRead(book),
                        ),
                        icon: Icon(
                          book.isInNextToRead
                              ? Icons.bookmark_remove_outlined
                              : Icons.bookmark_add_outlined,
                        ),
                        label: Text(
                          book.nextOrder == null
                              ? AppStrings.addToNextToRead
                              : AppStrings.removeFromNextToRead(
                                  book.nextOrder!,
                                ),
                        ),
                      ),
                    ),
                  ],

                  // もう一度読むボタン（completedステータス時のみ）
                  if (book.status == ReadingStatus.completed)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _showReReadDialog(context, ref, book),
                        icon: const Icon(Icons.replay),
                        label: const Text(AppStrings.reRead),
                      ),
                    ),
                  const SizedBox(height: 24),

                  // 詳細情報
                  _buildInfoSection(context, ref, book),

                  const SizedBox(height: 16),

                  // 購入情報
                  PurchaseInfoSection(bookId: book.id),

                  const SizedBox(height: 16),

                  // メモセクション
                  _buildMemosSection(context, ref),

                  const SizedBox(height: 16),

                  // 読書履歴セクション
                  _buildHistorySection(context, ref, book),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCoverImage(BuildContext context, Book book) {
    final hasCover =
        (book.coverImage?.isNotEmpty ?? false) ||
        (book.coverUrl?.isNotEmpty ?? false);
    if (!hasCover) {
      return _buildPlaceholder(context);
    }
    return SizedBox(
      width: double.infinity,
      height: 250,
      child: BookCoverPicture(
        book: book,
        fit: BoxFit.contain,
        placeholder: _buildPlaceholder,
      ),
    );
  }

  Widget _buildPlaceholder(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 200,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(
        child: Icon(
          Icons.menu_book,
          size: 80,
          color: Theme.of(context).colorScheme.outline,
        ),
      ),
    );
  }

  Widget _buildInfoSection(BuildContext context, WidgetRef ref, Book book) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.detailInfo,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const Divider(),
            _buildEditableTextRow(
              context,
              label: AppStrings.seriesTitleLabel,
              value: book.seriesTitle,
              onEdit: () => _editSeriesTitle(context, ref, book),
            ),
            _buildEditableTextRow(
              context,
              label: AppStrings.volumeNumberLabel,
              value: book.volumeNumber != null
                  ? AppStrings.volumeLabel(
                      formatVolumeNumber(book.volumeNumber!),
                    )
                  : null,
              onEdit: () => _editVolumeNumber(context, ref, book),
            ),
            _SeriesLink(book: book),
            _buildEditableTextRow(
              context,
              label: AppStrings.publisherLabel,
              value: book.publisher,
              onEdit: () => _editPublisher(context, ref, book),
            ),
            _buildEditableTextRow(
              context,
              label: AppStrings.isbn,
              value: book.isbn,
              onEdit: () => _editIsbn(context, ref, book),
            ),
            _buildEditableTextRow(
              context,
              label: AppStrings.price,
              value: book.price != null ? formatYen(book.price!) : null,
              onEdit: () => _editPrice(context, ref, book),
            ),
            _buildEditableTextRow(
              context,
              label: AppStrings.totalPages,
              value: book.totalPages != null
                  ? AppStrings.pageCount(book.totalPages!)
                  : null,
              onEdit: () => _editTotalPages(context, ref, book),
            ),
            _buildInfoRow(
              context,
              AppStrings.registeredDate,
              formatDate(book.createdAt),
            ),
            if (book.status == ReadingStatus.reading ||
                book.status == ReadingStatus.completed)
              _buildEditableDateRow(
                context,
                AppStrings.startedDate,
                book.startedAt,
                (date) async {
                  final updatedBook = book.copyWith(startedAt: date);
                  await ref
                      .read(booksProvider.notifier)
                      .updateBook(updatedBook);
                },
              ),
            if (book.status == ReadingStatus.completed)
              _buildEditableDateRow(
                context,
                AppStrings.completedDate,
                book.completedAt,
                (date) async {
                  final updatedBook = book.copyWith(completedAt: date);
                  await ref
                      .read(booksProvider.notifier)
                      .updateBook(updatedBook);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMemosSection(BuildContext context, WidgetRef ref) {
    final memosAsync = ref.watch(bookMemosProvider(bookId));

    return memosAsync.when(
      data: (memos) {
        // メモをタイプ別にグルーピング
        final grouped = <MemoType, List<BookMemo>>{};
        for (final memo in memos) {
          grouped.putIfAbsent(memo.type, () => []).add(memo);
        }

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppStrings.memosTitle(memos.length),
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton.icon(
                          onPressed: () => _navigateToMemoForm(
                            context,
                            ref,
                            type: MemoType.quote,
                          ),
                          icon: const Icon(Icons.format_quote),
                          label: const Text(AppStrings.addQuote),
                        ),
                        IconButton(
                          onPressed: () => _navigateToMemoForm(context, ref),
                          icon: const Icon(Icons.add),
                          tooltip: AppStrings.addMemo,
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(),
                if (memos.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      AppStrings.noMemos,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                  ),
                // タイプ別にメモを表示
                ...MemoType.values.where((type) => grouped.containsKey(type)).expand((
                  type,
                ) {
                  final typeMemos = grouped[type]!;
                  final completedCount = type == MemoType.action
                      ? typeMemos.where((m) => m.isCompleted == true).length
                      : 0;
                  final typeLabel = type == MemoType.action
                      ? '${type.icon} ${type.displayName} ($completedCount/${typeMemos.length})'
                      : '${type.icon} ${type.displayName} (${typeMemos.length})';

                  return [
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 4),
                      child: Text(
                        typeLabel,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    ...typeMemos.map(
                      (memo) => _buildMemoItem(context, ref, memo),
                    ),
                  ];
                }),
              ],
            ),
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.memoLoadError,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: Theme.of(context).colorScheme.error),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => ref.invalidate(bookMemosProvider(bookId)),
                child: const Text(AppStrings.retry),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMemoItem(BuildContext context, WidgetRef ref, BookMemo memo) {
    final String prefix;
    if (memo.section != null && memo.page == null) {
      prefix = '${memo.section}: ';
    } else if (memo.page != null) {
      prefix = 'p.${memo.page} ';
    } else {
      prefix = '';
    }

    return Dismissible(
      key: ValueKey(memo.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: Theme.of(context).colorScheme.error,
        child: Icon(Icons.delete, color: Theme.of(context).colorScheme.onError),
      ),
      confirmDismiss: (direction) async {
        return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text(AppStrings.deleteMemo),
            content: const Text(AppStrings.deleteMemoConfirm),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text(AppStrings.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                ),
                child: const Text(AppStrings.delete),
              ),
            ],
          ),
        );
      },
      onDismissed: (_) async {
        final repository = ref.read(bookMemoRepositoryProvider);
        try {
          await repository.deleteMemo(memo.id);
        } catch (e, stackTrace) {
          _log.error('メモの削除に失敗', e, stackTrace);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text(AppStrings.memoDeleteError)),
            );
          }
        } finally {
          // 本の更新日時が変わるので、本棚の並びも取り直す
          ref
            ..invalidate(bookMemosProvider(bookId))
            ..invalidate(booksProvider);
        }
      },
      child: InkWell(
        onTap: () => _navigateToMemoEdit(context, ref, memo),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (memo.type == MemoType.action)
                GestureDetector(
                  onTap: () async {
                    final repository = ref.read(bookMemoRepositoryProvider);
                    try {
                      await repository.updateMemo(
                        memo.copyWith(
                          isCompleted: !(memo.isCompleted ?? false),
                        ),
                      );
                      ref
                        ..invalidate(bookMemosProvider(bookId))
                        ..invalidate(booksProvider);
                    } catch (e, stackTrace) {
                      _log.error('TODO の切り替えに失敗', e, stackTrace);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(AppStrings.memoUpdateError),
                          ),
                        );
                      }
                    }
                  },
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: IgnorePointer(
                      child: Checkbox(
                        value: memo.isCompleted ?? false,
                        onChanged: (_) {},
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ),
                ),
              if (memo.type == MemoType.action) const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (memo.type == MemoType.quote)
                      MemoQuoteView(memo: memo)
                    // 写真だけのメモは本文が空のことがある
                    else if (memo.content.trim().isNotEmpty ||
                        prefix.isNotEmpty)
                      Text(
                        '$prefix${memo.content}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          decoration:
                              memo.type == MemoType.action &&
                                  memo.isCompleted == true
                              ? TextDecoration.lineThrough
                              : null,
                          color:
                              memo.type == MemoType.action &&
                                  memo.isCompleted == true
                              ? Theme.of(context).colorScheme.outline
                              : null,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (memo.images.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      MemoImageStrip(images: memo.images),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(value, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }

  /// 値と鉛筆ボタンを並べた行（未設定なら「未設定」をグレーで表示）
  Widget _buildEditableTextRow(
    BuildContext context, {
    required String label,
    required String? value,
    required VoidCallback onEdit,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value ?? AppStrings.notSet,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: value == null
                    ? Theme.of(context).colorScheme.outline
                    : null,
              ),
            ),
          ),
          IconButton(
            onPressed: onEdit,
            icon: Icon(
              Icons.edit,
              size: 20,
              color: Theme.of(context).colorScheme.primary,
            ),
            tooltip: AppStrings.editItem(label),
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          ),
        ],
      ),
    );
  }

  Future<void> _editPublisher(
    BuildContext context,
    WidgetRef ref,
    Book book,
  ) async {
    final text = await showTextEditDialog(
      context,
      title: AppStrings.editItem(AppStrings.publisherLabel),
      label: AppStrings.publisherLabel,
      initialValue: book.publisher ?? '',
      hintText: AppStrings.publisherHint,
    );
    if (text == null) {
      return;
    }
    await _saveBook(ref, book.copyWith(publisher: text.isEmpty ? null : text));
  }

  Future<void> _editIsbn(BuildContext context, WidgetRef ref, Book book) async {
    final text = await showTextEditDialog(
      context,
      title: AppStrings.editItem(AppStrings.isbn),
      label: AppStrings.isbn,
      initialValue: book.isbn ?? '',
      hintText: AppStrings.isbnHint,
    );
    if (text == null) {
      return;
    }
    await _saveBook(ref, book.copyWith(isbn: text.isEmpty ? null : text));
  }

  Future<void> _editPrice(
    BuildContext context,
    WidgetRef ref,
    Book book,
  ) async {
    final text = await showTextEditDialog(
      context,
      title: AppStrings.editItem(AppStrings.price),
      label: AppStrings.price,
      initialValue: book.price?.toString() ?? '',
      hintText: AppStrings.priceHint,
      prefixText: AppStrings.pricePrefix,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      validator: (value) {
        if (value != null && value.isNotEmpty && int.tryParse(value) == null) {
          return AppStrings.priceTooLarge;
        }
        return null;
      },
    );
    if (text == null) {
      return;
    }
    await _saveBook(ref, book.copyWith(price: int.tryParse(text)));
  }

  Future<void> _editTotalPages(
    BuildContext context,
    WidgetRef ref,
    Book book,
  ) async {
    final text = await showTextEditDialog(
      context,
      title: AppStrings.editItem(AppStrings.totalPages),
      label: AppStrings.totalPages,
      initialValue: book.totalPages?.toString() ?? '',
      hintText: AppStrings.totalPagesHint,
      keyboardType: TextInputType.number,
      inputFormatters: pageInputFormatters,
      validator: validatePageInput,
    );
    if (text == null) {
      return;
    }
    final total = parsePageInput(text);
    // 読んだページが新しい総ページ数を超えるなら、総ページ数に合わせる
    final current = book.currentPage;
    await _saveBook(
      ref,
      book.copyWith(
        totalPages: total,
        currentPage: total != null && current != null && current > total
            ? total
            : current,
      ),
    );
  }

  Future<void> _editSeriesTitle(
    BuildContext context,
    WidgetRef ref,
    Book book,
  ) async {
    final text = await showTextEditDialog(
      context,
      title: AppStrings.editItem(AppStrings.seriesTitleLabel),
      label: AppStrings.seriesTitleLabel,
      initialValue: book.seriesTitle ?? '',
      hintText: AppStrings.seriesTitleHint,
    );
    if (text == null) {
      return;
    }
    await _saveBook(
      ref,
      book.copyWith(seriesTitle: text.isEmpty ? null : text),
    );
  }

  Future<void> _editVolumeNumber(
    BuildContext context,
    WidgetRef ref,
    Book book,
  ) async {
    final text = await showTextEditDialog(
      context,
      title: AppStrings.editItem(AppStrings.volumeNumberLabel),
      label: AppStrings.volumeNumberLabel,
      initialValue: book.volumeNumber != null
          ? formatVolumeNumber(book.volumeNumber!)
          : '',
      hintText: AppStrings.volumeNumberHint,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      validator: (value) {
        try {
          parseVolumeInput(value ?? '');
          return null;
        } on FormatException {
          return AppStrings.volumeNumberInvalid;
        }
      },
    );
    if (text == null) {
      return;
    }
    await _saveBook(ref, book.copyWith(volumeNumber: parseVolumeInput(text)));
  }

  Future<void> _editCurrentPage(
    BuildContext context,
    WidgetRef ref,
    Book book,
  ) async {
    final text = await showTextEditDialog(
      context,
      title: AppStrings.updateCurrentPage,
      label: AppStrings.currentPage,
      initialValue: book.currentPage?.toString() ?? '',
      hintText: AppStrings.currentPageHint,
      keyboardType: TextInputType.number,
      inputFormatters: pageInputFormatters,
      validator: (value) =>
          validatePageInput(value, allowZero: true, max: book.totalPages),
    );
    if (text == null) {
      return;
    }
    await _saveBook(
      ref,
      book.copyWith(currentPage: parsePageInput(text, allowZero: true)),
    );
  }

  Future<void> _saveBook(WidgetRef ref, Book book) async {
    await ref.read(booksProvider.notifier).updateBook(book);
  }

  Widget _buildEditableDateRow(
    BuildContext context,
    String label,
    DateTime? date,
    Future<void> Function(DateTime) onDateChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              date != null ? formatDate(date) : AppStrings.notSet,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: date == null
                    ? Theme.of(context).colorScheme.outline
                    : null,
              ),
            ),
          ),
          IconButton(
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: date ?? DateTime.now(),
                firstDate: DateTime(2000),
                lastDate: DateTime.now(),
              );
              if (picked != null) {
                await onDateChanged(picked);
              }
            },
            icon: Icon(
              Icons.edit_calendar,
              size: 20,
              color: Theme.of(context).colorScheme.primary,
            ),
            tooltip: AppStrings.editItem(label),
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          ),
        ],
      ),
    );
  }

  Widget _buildHistorySection(BuildContext context, WidgetRef ref, Book book) {
    final historiesAsync = ref.watch(readingHistoriesProvider(bookId));
    final hasCurrentSession =
        book.startedAt != null || book.completedAt != null;

    return historiesAsync.when(
      data: (histories) {
        if (histories.isEmpty && !hasCurrentSession) {
          return const SizedBox.shrink();
        }
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.readingHistory,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const Divider(),
                // 過去の履歴
                ...histories.asMap().entries.map((entry) {
                  final index = entry.key;
                  final history = entry.value;
                  return _buildHistoryRow(
                    context,
                    index + 1,
                    startedAt: history.startedAt,
                    completedAt: history.completedAt,
                  );
                }),
                // 現在の読書セッション
                if (hasCurrentSession)
                  _buildHistoryRow(
                    context,
                    histories.length + 1,
                    startedAt: book.startedAt,
                    completedAt: book.completedAt,
                    isCurrent: true,
                  ),
              ],
            ),
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stackTrace) {
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.readingHistoryLoadError,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: Theme.of(context).colorScheme.error),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () {
                      ref.invalidate(readingHistoriesProvider(bookId));
                    },
                    child: const Text(AppStrings.retry),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHistoryRow(
    BuildContext context,
    int readCount, {
    required DateTime? startedAt,
    required DateTime? completedAt,
    bool isCurrent = false,
  }) {
    final startStr = startedAt != null
        ? formatDate(startedAt)
        : AppStrings.unknown;
    final endStr = completedAt != null
        ? formatDate(completedAt)
        : AppStrings.statusReading;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        AppStrings.readingHistoryRow(readCount, startStr, endStr),
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(fontWeight: isCurrent ? FontWeight.bold : null),
      ),
    );
  }

  Future<void> _updateStatus(
    WidgetRef ref,
    String bookId,
    ReadingStatus status,
  ) async {
    await ref.read(booksProvider.notifier).updateBookStatus(bookId, status);
  }

  Future<void> _toggleFavorite(WidgetRef ref, Book book) async {
    await ref.read(booksProvider.notifier).toggleFavorite(book);
  }

  /// 未購入の本を購入済み（積読）にする
  Future<void> _markAsPurchased(
    BuildContext context,
    WidgetRef ref,
    Book book,
  ) async {
    await _updateStatus(ref, book.id, ReadingStatus.tsundoku);
    if (context.mounted) {
      // 続けて購入情報（購入日・購入先など）を記録できるようにする
      ScaffoldMessenger.of(context).showSnackBar(
        actionSnackBar(
          context,
          content: const Text(AppStrings.movedToTsundoku),
          actionLabel: AppStrings.recordPurchaseInfo,
          onPressed: () => unawaited(openPurchaseInfoForm(context, book.id)),
        ),
      );
    }
  }

  Future<void> _updateRating(WidgetRef ref, Book book, int? rating) async {
    await ref
        .read(booksProvider.notifier)
        .updateBook(book.copyWith(rating: rating));
  }

  Future<void> _navigateToMemoForm(
    BuildContext context,
    WidgetRef ref, {
    MemoType type = MemoType.note,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => MemoFormScreen(bookId: bookId, initialType: type),
      ),
    );
  }

  Future<void> _navigateToMemoEdit(
    BuildContext context,
    WidgetRef ref,
    BookMemo memo,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => MemoFormScreen(bookId: bookId, memo: memo),
      ),
    );
  }

  Future<void> _navigateToEdit(BuildContext context, Book book) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (context) => BookFormScreen(book: book)));
  }

  Future<void> _showDeleteDialog(
    BuildContext context,
    WidgetRef ref,
    Book book,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(AppStrings.deleteBookTitle),
        content: Text(AppStrings.deleteBookConfirm(book.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text(AppStrings.delete),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await ref.read(booksProvider.notifier).deleteBook(book.id);
      if (context.mounted) {
        final messenger = ScaffoldMessenger.of(context);
        if (!isPane) {
          Navigator.of(context).pop();
        }
        messenger.showSnackBar(
          const SnackBar(content: Text(AppStrings.bookDeleted)),
        );
      }
    }
  }

  Future<void> _showReReadDialog(
    BuildContext context,
    WidgetRef ref,
    Book book,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(AppStrings.reRead),
        content: Text(AppStrings.reReadConfirm(book.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(AppStrings.reRead),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(booksProvider.notifier).reReadBook(book.id);
    }
  }
}

/// 同じシリーズの本が2冊以上あるとき、シリーズの画面を開くボタン
class _SeriesLink extends ConsumerWidget {
  const _SeriesLink({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = book.seriesKey;
    final count = key == null
        ? 0
        : ref.watch(seriesBooksProvider(key)).valueOrNull?.length ?? 0;
    if (key == null || count < 2) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        icon: const Icon(Icons.layers_outlined),
        label: Text(
          '${AppStrings.showSeriesBooks}（${AppStrings.seriesBookCount(count)}）',
        ),
        onPressed: () => unawaited(
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (context) => SeriesScreen(seriesKey: key),
            ),
          ),
        ),
      ),
    );
  }
}
