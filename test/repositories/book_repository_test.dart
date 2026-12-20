import 'dart:io';

import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/repositories/book_repository.dart';
import 'package:book_manager/services/image_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late String dbPath;
  late Directory tempDir;
  late BookRepository repository;
  late CoverImageStorage covers;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // テストファイルは並列実行されるため、ファイルごとに別のディレクトリを使う
    tempDir = await Directory.systemTemp.createTemp('book_manager_test');
    await databaseFactory.setDatabasesPath(tempDir.path);
  });

  tearDownAll(() async {
    await tempDir.delete(recursive: true);
  });

  setUp(() async {
    await DatabaseHelper.resetForTest();
    dbPath = join(await getDatabasesPath(), 'book_manager.db');
    await deleteDatabase(dbPath);
    final coverBase = await tempDir.createTemp('covers');
    covers = CoverImageStorage(baseDirectory: () async => coverBase);
    repository = BookRepository(coverStorage: covers);
  });

  tearDown(() async {
    await DatabaseHelper.resetForTest();
    await deleteDatabase(dbPath);
  });

  test('積読で登録すると価格を保存し、読書日は設定しない', () async {
    final added = await repository.addBook(
      title: 'こころ',
      author: '夏目漱石',
      price: 1980,
    );

    final saved = await repository.getBookById(added.id);
    expect(saved?.status, ReadingStatus.tsundoku);
    expect(saved?.price, 1980);
    expect(saved?.startedAt, isNull);
    expect(saved?.completedAt, isNull);
  });

  test('ステータスを指定しなければ積読で登録する', () async {
    final added = await repository.addBook(title: 'こころ', author: '夏目漱石');

    final saved = await repository.getBookById(added.id);
    expect(saved?.status, ReadingStatus.tsundoku);
  });

  test('積読に戻すと読書開始日・読了日をクリアする', () async {
    final added = await repository.addBook(
      title: 'こころ',
      author: '夏目漱石',
      status: ReadingStatus.completed,
    );

    final updated = await repository.updateBook(
      added.copyWith(status: ReadingStatus.tsundoku),
    );

    expect(updated.startedAt, isNull);
    expect(updated.completedAt, isNull);
    final saved = await repository.getBookById(added.id);
    expect(saved?.status, ReadingStatus.tsundoku);
    expect(saved?.startedAt, isNull);
  });

  test('積読から読書中にすると読書開始日を自動設定する', () async {
    final added = await repository.addBook(title: 'こころ', author: '夏目漱石');

    final updated = await repository.updateBook(
      added.copyWith(status: ReadingStatus.reading),
    );

    expect(updated.startedAt, isNotNull);
    expect(updated.completedAt, isNull);
  });

  test('積読で絞り込める', () async {
    await repository.addBook(title: 'A', author: '');
    await repository.addBook(
      title: 'B',
      author: '',
      status: ReadingStatus.wishlist,
    );

    final books = await repository.getBooksByStatus(ReadingStatus.tsundoku);
    expect(books.map((b) => b.title), ['A']);
  });

  test('お気に入りを保存し、ステータスや読書日は変わらない', () async {
    final added = await repository.addBook(
      title: 'こころ',
      author: '夏目漱石',
      status: ReadingStatus.reading,
    );

    await repository.updateBook(added.copyWith(isFavorite: true));

    final saved = await repository.getBookById(added.id);
    expect(saved?.isFavorite, isTrue);
    expect(saved?.status, ReadingStatus.reading);
    // DB にはミリ秒で保存されるため、ミリ秒どうしで比べる
    expect(
      saved?.startedAt?.millisecondsSinceEpoch,
      added.startedAt?.millisecondsSinceEpoch,
    );
  });

  group('ページ数', () {
    test('読了にすると、読んだページを総ページ数に合わせる', () async {
      final added = await repository.addBook(
        title: 'こころ',
        author: '',
        status: ReadingStatus.reading,
        totalPages: 320,
        currentPage: 120,
      );
      expect(added.currentPage, 120);

      await repository.updateBook(
        added.copyWith(status: ReadingStatus.completed),
      );

      final saved = await repository.getBookById(added.id);
      expect(saved?.totalPages, 320);
      expect(saved?.currentPage, 320);
    });

    test('読了で登録すると、読んだページは総ページ数になる', () async {
      final added = await repository.addBook(
        title: 'こころ',
        author: '',
        status: ReadingStatus.completed,
        totalPages: 320,
      );

      expect(added.currentPage, 320);
    });

    test('積読・未購入に戻すと読んだページをクリアし、総ページ数は残す', () async {
      final added = await repository.addBook(
        title: 'こころ',
        author: '',
        status: ReadingStatus.reading,
        totalPages: 320,
        currentPage: 120,
      );

      await repository.updateBook(
        added.copyWith(status: ReadingStatus.tsundoku),
      );

      final saved = await repository.getBookById(added.id);
      expect(saved?.currentPage, isNull);
      expect(saved?.totalPages, 320);
    });

    test('総ページ数が分からない読了の本は、読んだページをそのまま残す', () async {
      final added = await repository.addBook(
        title: 'こころ',
        author: '',
        status: ReadingStatus.reading,
        currentPage: 50,
      );

      await repository.updateBook(
        added.copyWith(status: ReadingStatus.completed),
      );

      expect((await repository.getBookById(added.id))?.currentPage, 50);
    });
  });

  group('表紙の写真', () {
    /// 撮った写真の代わりの一時ファイル
    Future<String> photo(String name) async {
      final file = File(join(tempDir.path, name));
      await file.writeAsBytes([1, 2, 3]);
      return file.path;
    }

    Future<List<String>> coverFileNames() async => [
      for (final entity in (await covers.directory()).listSync())
        basename(entity.path),
    ]..sort();

    test('写した写真を付けて登録でき、DB にはファイル名だけを持つ', () async {
      final name = await repository.saveCoverImageFile(await photo('a.jpg'));
      final added = await repository.addBook(
        title: 'こころ',
        author: '夏目漱石',
        coverImage: name,
      );

      expect((await repository.getBookById(added.id))!.coverImage, name);
      expect(await coverFileNames(), [name]);
    });

    test('表紙の写真を変えたり外したりすると、前の写真のファイルを消す', () async {
      final first = await repository.saveCoverImageFile(await photo('a.jpg'));
      final book = await repository.addBook(
        title: 'こころ',
        author: '',
        coverImage: first,
      );

      final second = await repository.saveCoverImageFile(await photo('b.jpg'));
      await repository.updateBook(book.copyWith(coverImage: second));
      expect(await coverFileNames(), [second]);

      await repository.updateBook(book.copyWith(coverImage: null));
      expect(await coverFileNames(), isEmpty);
    });

    test('本を消すと、表紙の写真のファイルも消す（ほかの本の写真は残す）', () async {
      final gone = await repository.saveCoverImageFile(await photo('a.jpg'));
      final kept = await repository.saveCoverImageFile(await photo('b.jpg'));
      final book = await repository.addBook(
        title: 'こころ',
        author: '',
        coverImage: gone,
      );
      await repository.addBook(title: '三四郎', author: '', coverImage: kept);

      await repository.deleteBook(book.id);

      expect(await coverFileNames(), [kept]);
    });

    test('写したばかりで保存前の写真は、ほかの本の片付けで消さない', () async {
      final old = await repository.saveCoverImageFile(await photo('a.jpg'));
      final book = await repository.addBook(
        title: 'こころ',
        author: '',
        coverImage: old,
      );
      // 別の本の登録画面で撮った（まだ保存していない）
      final pending = await repository.saveCoverImageFile(await photo('b.jpg'));

      await repository.deleteBook(book.id);

      expect(await coverFileNames(), [pending]);
    });
  });
}
