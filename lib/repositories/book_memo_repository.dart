import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/book_memo.dart';
import 'package:book_manager/models/memo_image.dart';
import 'package:book_manager/services/image_storage.dart';

/// メモのリポジトリ（データアクセス層）
class BookMemoRepository {
  BookMemoRepository({DatabaseHelper? dbHelper, MemoImageStorage? imageStorage})
    : _dbHelper = dbHelper ?? DatabaseHelper(),
      _imageStorage = imageStorage ?? MemoImageStorage();

  final DatabaseHelper _dbHelper;
  final MemoImageStorage _imageStorage;

  /// メモを追加
  Future<BookMemo> addMemo({
    required String bookId,
    required MemoType type,
    required String content,
    int? page,
    String? section,
    bool? isCompleted,
    String? comment,
  }) async {
    final now = DateTime.now();
    final memo = BookMemo(
      id: 0, // AUTOINCREMENTで自動採番
      bookId: bookId,
      type: type,
      content: content,
      page: page,
      section: section,
      isCompleted: isCompleted,
      comment: comment,
      createdAt: now,
      updatedAt: now,
    );

    final map = memo.toMap();
    map.remove('id'); // AUTOINCREMENTのため除外
    final id = await _dbHelper.insertMemo(map);
    await _dbHelper.touchBook(bookId, now);
    return memo.copyWith(id: id);
  }

  /// 本IDでメモを取得（付けた画像も一緒に）
  Future<List<BookMemo>> getMemosByBookId(String bookId) async {
    final maps = await _dbHelper.queryMemosByBookId(bookId);
    final imagesByMemo = <int, List<MemoImage>>{};
    for (final row in await _dbHelper.queryMemoImagesByBookId(bookId)) {
      final image = MemoImage.fromMap(row);
      (imagesByMemo[image.memoId] ??= []).add(image);
    }
    return [
      for (final map in maps)
        BookMemo.fromMap(map)
            .copyWith(images: imagesByMemo[map['id'] as int] ?? const []),
    ];
  }

  /// メモを更新
  Future<BookMemo> updateMemo(BookMemo memo) async {
    final updatedMemo = memo.copyWith(updatedAt: DateTime.now());
    await _dbHelper.updateMemo(updatedMemo.toMap());
    await _dbHelper.touchBook(memo.bookId, updatedMemo.updatedAt);
    return updatedMemo;
  }

  /// 選んだ・撮った画像（一時ファイル）をアプリのフォルダに写し、ファイル名を返す
  Future<String> saveImageFile(String sourcePath) {
    return _imageStorage.save(sourcePath);
  }

  /// メモの画像を [fileNames] の並びにし、使わなくなった画像のファイルを消す
  Future<void> setImages(int memoId, List<String> fileNames) async {
    await _dbHelper.replaceMemoImages(
      memoId,
      fileNames,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    _imageStorage.markAttached(fileNames);
    await cleanUpImageFiles();
  }

  /// メモを削除（付けた画像のファイルも消す）
  Future<void> deleteMemo(int id) async {
    final bookId = await _dbHelper.queryBookIdOfMemo(id);
    await _dbHelper.deleteMemo(id);
    if (bookId != null) {
      await _dbHelper.touchBook(bookId, DateTime.now());
    }
    await cleanUpImageFiles();
  }

  /// 本IDでメモを全削除（付けた画像のファイルも消す）
  Future<void> deleteMemosByBookId(String bookId) async {
    await _dbHelper.deleteMemosByBookId(bookId);
    await cleanUpImageFiles();
  }

  /// どのメモにも付いていない画像のファイルを消す
  Future<void> cleanUpImageFiles() async {
    await _imageStorage.removeUnused(
      await _dbHelper.queryAllMemoImageFileNames(),
    );
  }
}
