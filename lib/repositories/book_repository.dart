import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/services/image_storage.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:uuid/uuid.dart';

const _log = AppLogger('BookRepository');

/// 本のリポジトリ（データアクセス層）
class BookRepository {
  BookRepository({
    DatabaseHelper? dbHelper,
    Uuid? uuid,
    CoverImageStorage? coverStorage,
  }) : _dbHelper = dbHelper ?? DatabaseHelper(),
       _uuid = uuid ?? const Uuid(),
       _coverStorage = coverStorage ?? CoverImageStorage();
  final DatabaseHelper _dbHelper;
  final Uuid _uuid;
  final CoverImageStorage _coverStorage;

  /// 撮った・選んだ表紙の写真をアプリのフォルダに写し、付けたファイル名を返す
  Future<String> saveCoverImageFile(String sourcePath) {
    return _coverStorage.save(sourcePath);
  }

  /// どの本にも付けていない表紙の写真のファイルを消す
  ///
  /// 片付けに失敗しても、本の保存・削除は終わっているので、ログに残すだけにする。
  Future<void> cleanUpCoverImageFiles() async {
    try {
      await _coverStorage.removeUnused(
        await _dbHelper.queryAllCoverImageFileNames(),
      );
    } catch (e, stackTrace) {
      _log.error('使わなくなった表紙の写真の片付けに失敗', e, stackTrace);
    }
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
      publisher: publisher,
      isbn: isbn,
      coverUrl: coverUrl,
      coverImage: coverImage,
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
      updatedAt: now,
    );

    await _dbHelper.insert(book.toMap());
    if (coverImage != null) {
      _coverStorage.markAttached([coverImage]);
    }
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
  ///
  /// 更新日時を今にする。お気に入りの付け外しのように、本棚の並びを変えたくない
  /// 操作では [touch] を false にして、更新日時をそのままにする。
  Future<Book> updateBook(Book book, {bool touch = true}) async {
    final now = DateTime.now();
    Book updatedBook = touch ? book.copyWith(updatedAt: now) : book;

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

    // 表紙の写真を変えた・外したときは、前の写真のファイルを片付ける
    final before = await getBookById(book.id);
    // 「次に読む」の順番は DB のものを使う（update では保存しない）
    updatedBook = updatedBook.copyWith(nextOrder: before?.nextOrder);
    await _dbHelper.update(updatedBook.toMap());
    // 読み始めた（読書中・読了にした）本は「次に読む」から外す
    if (updatedBook.isInNextToRead && !updatedBook.status.isNotStarted) {
      await _dbHelper.removeFromNextToRead(book.id);
      updatedBook = updatedBook.copyWith(nextOrder: null);
    }
    if (updatedBook.coverImage case final coverImage?) {
      _coverStorage.markAttached([coverImage]);
    }
    if (before?.coverImage != null &&
        before?.coverImage != updatedBook.coverImage) {
      await cleanUpCoverImageFiles();
    }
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

  /// 本を「次に読む」の最後に足す
  ///
  /// 本棚の並びがすぐ変わると押しにくいので、更新日時は変えない（お気に入りと同じ）。
  Future<void> addToNextToRead(String bookId) =>
      _dbHelper.addToNextToRead(bookId);

  /// 本を「次に読む」から外す（残りの順番は詰める）
  Future<void> removeFromNextToRead(String bookId) =>
      _dbHelper.removeFromNextToRead(bookId);

  /// 「次に読む」を [bookIds] の順に並べ替える
  Future<void> reorderNextToRead(List<String> bookIds) =>
      _dbHelper.reorderNextToRead(bookIds);

  /// 本を削除
  ///
  /// 「次に読む」に入っていた本なら、残りの順番を詰める。表紙の写真を付けていた本なら、そのファイルも片付ける。
  Future<void> deleteBook(String id) async {
    final book = await getBookById(id);
    await _dbHelper.delete(id);
    if (book?.coverImage != null) {
      await cleanUpCoverImageFiles();
    }
  }
}
