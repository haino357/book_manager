import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/book.dart';
import 'package:uuid/uuid.dart';

/// 本のリポジトリ（データアクセス層）
class BookRepository {
  BookRepository({DatabaseHelper? dbHelper, Uuid? uuid})
    : _dbHelper = dbHelper ?? DatabaseHelper(),
      _uuid = uuid ?? const Uuid();
  final DatabaseHelper _dbHelper;
  final Uuid _uuid;

  /// 本を追加
  Future<Book> addBook({
    required String title,
    required String author,
    String? isbn,
    String? coverUrl,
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
    final now = DateTime.now();

    // ステータスに応じて日付を自動設定（明示的に渡されていない場合）
    DateTime? effectiveStartedAt = startedAt;
    DateTime? effectiveCompletedAt = completedAt;
    if (status == ReadingStatus.reading) {
      effectiveStartedAt ??= now;
    } else if (status == ReadingStatus.completed) {
      effectiveStartedAt ??= now;
      effectiveCompletedAt ??= now;
    }

    final book = Book(
      id: _uuid.v4(),
      title: title,
      author: author,
      isbn: isbn,
      coverUrl: coverUrl,
      status: status,
      createdAt: now,
      startedAt: effectiveStartedAt,
      completedAt: effectiveCompletedAt,
      rating: rating,
      price: price,
      totalPages: totalPages,
      currentPage: _pageForStatus(status, totalPages, currentPage),
      seriesTitle: seriesTitle,
      volumeNumber: volumeNumber,
    );

    await _dbHelper.insert(book.toMap());
    return book;
  }

  /// 全ての本を取得
  Future<List<Book>> getAllBooks() async {
    final maps = await _dbHelper.queryAll();
    return maps.map((map) => Book.fromMap(map)).toList();
  }

  /// IDで本を取得
  Future<Book?> getBookById(String id) async {
    final map = await _dbHelper.queryById(id);
    return map != null ? Book.fromMap(map) : null;
  }

  /// ステータスで本を取得
  Future<List<Book>> getBooksByStatus(ReadingStatus status) async {
    final maps = await _dbHelper.queryByStatus(status.value);
    return maps.map((map) => Book.fromMap(map)).toList();
  }

  /// 本を更新
  Future<Book> updateBook(Book book) async {
    Book updatedBook = book;
    final now = DateTime.now();

    // reading に変更 → startedAt が null なら自動設定
    if (book.status == ReadingStatus.reading && book.startedAt == null) {
      updatedBook = updatedBook.copyWith(startedAt: now);
    }

    // completed に変更 → startedAt/completedAt が null なら自動設定
    if (book.status == ReadingStatus.completed) {
      if (updatedBook.startedAt == null) {
        updatedBook = updatedBook.copyWith(startedAt: now);
      }
      if (updatedBook.completedAt == null) {
        updatedBook = updatedBook.copyWith(completedAt: now);
      }
    }

    // completed 以外に変更 → completedAt クリア
    if (book.status != ReadingStatus.completed && book.completedAt != null) {
      updatedBook = updatedBook.copyWith(completedAt: null);
    }

    // wishlist / tsundoku に変更 → startedAt もクリア
    if (book.status.isNotStarted && book.startedAt != null) {
      updatedBook = updatedBook.copyWith(startedAt: null);
    }

    // 読んだページをステータスに合わせる（読了なら最後まで、未読ならなし）
    final page = _pageForStatus(
      updatedBook.status,
      updatedBook.totalPages,
      updatedBook.currentPage,
    );
    if (page != updatedBook.currentPage) {
      updatedBook = updatedBook.copyWith(currentPage: page);
    }

    await _dbHelper.update(updatedBook.toMap());
    return updatedBook;
  }

  /// ステータスに合った「読んだページ」
  ///
  /// 読了で総ページ数が分かっていれば最後のページ、
  /// まだ読み始めていない（未購入・積読）ならなし、それ以外は入力のまま。
  static int? _pageForStatus(
    ReadingStatus status,
    int? totalPages,
    int? currentPage,
  ) {
    if (status == ReadingStatus.completed && totalPages != null) {
      return totalPages;
    }
    if (status.isNotStarted) {
      return null;
    }
    return currentPage;
  }

  /// 本を削除
  Future<void> deleteBook(String id) async {
    await _dbHelper.delete(id);
  }
}
