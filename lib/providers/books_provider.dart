import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_history.dart';
import 'package:book_manager/models/shelf_entry.dart';
import 'package:book_manager/providers/auto_reading_log_provider.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:book_manager/providers/book_sort_provider.dart';
import 'package:book_manager/providers/cover_image_provider.dart';
import 'package:book_manager/providers/shelf_settings_provider.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/repositories/book_repository.dart';
import 'package:book_manager/repositories/reading_history_repository.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

const _log = AppLogger('Books');

/// リポジトリのプロバイダー
final bookRepositoryProvider = Provider<BookRepository>((ref) {
  return BookRepository(coverStorage: ref.read(coverImageStorageProvider));
});

/// 読書履歴リポジトリのプロバイダー
final readingHistoryRepositoryProvider = Provider<ReadingHistoryRepository>((
  ref,
) {
  return ReadingHistoryRepository();
});

/// 選択中のフィルターステータス（nullは全て）
final selectedStatusFilterProvider = StateProvider<ReadingStatus?>((ref) {
  return null;
});

/// お気に入りのみ表示するか
final favoriteOnlyFilterProvider = StateProvider<bool>((ref) => false);

/// テキスト検索クエリ
final searchQueryProvider = StateProvider<String>((ref) => '');

/// 本のリストを管理するNotifier
class BooksNotifier extends AsyncNotifier<List<Book>> {
  @override
  Future<List<Book>> build() async {
    return await _fetchBooks();
  }

  Future<List<Book>> _fetchBooks() async {
    final repository = ref.read(bookRepositoryProvider);
    return await repository.getAllBooks();
  }

  /// 本を追加
  Future<Book> addBook({
    required String title,
    required String author,
    String? publisher,
    String? isbn,
    String? coverUrl,
    String? coverImage,
    ReadingStatus status = ReadingStatus.tsundoku,
    DateTime? startedAt,
    DateTime? completedAt,
    int? rating,
    int? price,
    int? totalPages,
    int? currentPage,
    String? seriesTitle,
    double? volumeNumber,
  }) async {
    final repository = ref.read(bookRepositoryProvider);
    final book = await repository.addBook(
      title: title,
      author: author,
      publisher: publisher,
      isbn: isbn,
      coverUrl: coverUrl,
      coverImage: coverImage,
      status: status,
      startedAt: startedAt,
      completedAt: completedAt,
      rating: rating,
      price: price,
      totalPages: totalPages,
      currentPage: currentPage,
      seriesTitle: seriesTitle,
      volumeNumber: volumeNumber,
    );
    _log.info('本を登録（${book.id}、${status.name}）');
    ref.invalidateSelf();
    return book;
  }

  /// 本を更新
  Future<void> updateBook(Book book) async {
    final repository = ref.read(bookRepositoryProvider);
    // 続けて更新しても読んだページ数を二重に数えないよう、画面の一覧ではなく保存済みの本とくらべる
    final before = await repository.getBookById(book.id);
    // リポジトリが読書開始日・読了日などをステータスに合わせるため、保存後の本でくらべる
    final saved = await repository.updateBook(book);
    _log.info('本を更新（${book.id}）');
    ref.invalidateSelf();
    if (before != null) {
      await ref.read(autoReadingLoggerProvider).record(before, saved);
    }
  }

  /// 本のステータスを更新
  Future<void> updateBookStatus(String bookId, ReadingStatus status) async {
    final repository = ref.read(bookRepositoryProvider);
    final book = await repository.getBookById(bookId);
    if (book != null) {
      // リポジトリが読書開始日・読了日を入れるため、保存後の本でくらべる
      final saved = await repository.updateBook(book.copyWith(status: status));
      _log.info('ステータスを変更（$bookId、${book.status.name} → ${status.name}）');
      ref.invalidateSelf();
      await ref.read(autoReadingLoggerProvider).record(book, saved);
    }
  }

  /// お気に入りを切り替える
  Future<void> toggleFavorite(Book book) async {
    final repository = ref.read(bookRepositoryProvider);
    // 並びがすぐ変わると押しにくいので、更新日時は変えない
    await repository.updateBook(
      book.copyWith(isFavorite: !book.isFavorite),
      touch: false,
    );
    ref.invalidateSelf();
  }

  /// 本を「次に読む」に足す・外す
  Future<void> toggleNextToRead(Book book) async {
    final repository = ref.read(bookRepositoryProvider);
    if (book.isInNextToRead) {
      await repository.removeFromNextToRead(book.id);
      _log.info('次に読むから外す（${book.id}）');
    } else {
      await repository.addToNextToRead(book.id);
      _log.info('次に読むに足す（${book.id}）');
    }
    ref.invalidateSelf();
  }

  /// 「次に読む」を [books] の順に並べ替える
  Future<void> reorderNextToRead(List<Book> books) async {
    // 取り直すまでのあいだも並べ替えた順で見えるよう、先に手元の順番を変える
    final orders = {for (final (i, book) in books.indexed) book.id: i + 1};
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncData([
        for (final book in current)
          orders.containsKey(book.id)
              ? book.copyWith(nextOrder: orders[book.id])
              : book,
      ]);
    }
    await ref.read(bookRepositoryProvider).reorderNextToRead([
      for (final book in books) book.id,
    ]);
    _log.info('次に読むを並べ替え（${books.length}冊）');
    ref.invalidateSelf();
  }

  /// もう一度読む（再読）
  Future<void> reReadBook(String bookId) async {
    final repository = ref.read(bookRepositoryProvider);
    final historyRepository = ref.read(readingHistoryRepositoryProvider);
    final book = await repository.getBookById(bookId);
    if (book != null) {
      // 現在の読書記録を履歴に保存
      await historyRepository.addHistory(
        bookId: bookId,
        startedAt: book.startedAt,
        completedAt: book.completedAt,
      );
      // ステータスを読書中に変更、日付と読んだページをリセット
      final updatedBook = book.copyWith(
        status: ReadingStatus.reading,
        startedAt: DateTime.now(),
        completedAt: null,
        currentPage: null,
      );
      final saved = await repository.updateBook(updatedBook);
      _log.info('もう一度読む（$bookId）');
      ref
        ..invalidateSelf()
        ..invalidate(readingHistoriesProvider(bookId));
      await ref
          .read(autoReadingLoggerProvider)
          .record(book, saved, isReRead: true);
    }
  }

  /// 本を削除（関連履歴も削除）
  Future<void> deleteBook(String id) async {
    final repository = ref.read(bookRepositoryProvider);
    final historyRepository = ref.read(readingHistoryRepositoryProvider);
    await historyRepository.deleteHistoriesByBookId(id);
    await repository.deleteBook(id);
    _log.info('本を削除（$id）');
    // メモは本と一緒に消えるので、メモに付けていた画像のファイルも消す
    try {
      await ref.read(bookMemoRepositoryProvider).cleanUpImageFiles();
    } catch (e, stackTrace) {
      _log.error('本を消したあとのメモの画像の片付けに失敗', e, stackTrace);
    }
    ref.invalidateSelf();
    // 本とタグの紐付けも削除されるため、タグの冊数と絞り込みを取り直す
    ref
      ..invalidate(tagsProvider)
      ..invalidate(tagIdsByBookProvider);
  }
}

/// 本のリストプロバイダー
final booksProvider = AsyncNotifierProvider<BooksNotifier, List<Book>>(() {
  return BooksNotifier();
});

/// 「次に読む」の本（順番どおり）
final nextToReadProvider = Provider<List<Book>>((ref) {
  final books = ref.watch(booksProvider).valueOrNull ?? const [];
  return [
    for (final book in books)
      if (book.isInNextToRead) book,
  ]..sort((a, b) => a.nextOrder!.compareTo(b.nextOrder!));
});

/// 絞り込み・並び替えをした本のリスト
final filteredBooksProvider = Provider<AsyncValue<List<Book>>>((ref) {
  final booksAsync = ref.watch(booksProvider);
  final selectedStatus = ref.watch(selectedStatusFilterProvider);
  final favoriteOnly = ref.watch(favoriteOnlyFilterProvider);
  final query = ref.watch(searchQueryProvider).trim().toLowerCase();
  final selectedTagId = ref.watch(selectedTagFilterProvider);
  final sort = ref.watch(bookSortProvider);
  // タグで絞り込むときだけ、本とタグの紐付けを読み込む
  final tagIdsByBook = selectedTagId == null
      ? const AsyncData<Map<String, Set<int>>>({})
      : ref.watch(tagIdsByBookProvider);

  if (tagIdsByBook is AsyncError<Map<String, Set<int>>>) {
    return AsyncError(tagIdsByBook.error, tagIdsByBook.stackTrace);
  }
  if (!tagIdsByBook.hasValue) {
    return const AsyncLoading();
  }

  return booksAsync.whenData((books) {
    var filtered = books;
    if (selectedStatus != null) {
      filtered = filtered.where((b) => b.status == selectedStatus).toList();
    }
    if (favoriteOnly) {
      filtered = filtered.where((b) => b.isFavorite).toList();
    }
    if (selectedTagId != null) {
      final links = tagIdsByBook.requireValue;
      filtered = filtered
          .where((b) => links[b.id]?.contains(selectedTagId) ?? false)
          .toList();
    }
    if (query.isNotEmpty) {
      filtered = filtered
          .where(
            (b) =>
                b.title.toLowerCase().contains(query) ||
                b.author.toLowerCase().contains(query) ||
                (b.seriesTitle?.toLowerCase().contains(query) ?? false),
          )
          .toList();
    }
    return sort.apply(filtered);
  });
});

/// 本棚に並べる枠（シリーズをまとめる設定がオンなら、同じシリーズの本を1枠にする）
final shelfEntriesProvider = Provider<AsyncValue<List<ShelfEntry>>>((ref) {
  final shown = ref.watch(filteredBooksProvider);
  final all = ref.watch(booksProvider);
  final groupSeries = ref.watch(groupSeriesProvider);
  return shown.whenData(
    (books) => buildShelfEntries(
      shownBooks: books,
      allBooks: all.valueOrNull ?? books,
      groupSeries: groupSeries,
    ),
  );
});

/// 同じシリーズの本（巻数順。[seriesKey] は [Book.seriesKey]）
final seriesBooksProvider = Provider.family<AsyncValue<List<Book>>, String>((
  ref,
  seriesKey,
) {
  return ref
      .watch(booksProvider)
      .whenData(
        (books) =>
            sortSeriesBooks(books.where((b) => b.seriesKey == seriesKey)),
      );
});

/// 特定の本（本のリストから取り出す。見つからなければ null）
///
/// [booksProvider] から作るため、どの画面で本を更新・削除しても
/// 詳細画面などにすぐ反映される（個別に読み直す必要はない）。
final bookByIdProvider = Provider.family<AsyncValue<Book?>, String>((ref, id) {
  return ref
      .watch(booksProvider)
      .whenData((books) => books.where((b) => b.id == id).firstOrNull);
});

/// 特定の本の読書履歴を取得するプロバイダー
final readingHistoriesProvider =
    FutureProvider.family<List<ReadingHistory>, String>((ref, bookId) async {
      final repository = ref.read(readingHistoryRepositoryProvider);
      return await repository.getHistoriesByBookId(bookId);
    });
