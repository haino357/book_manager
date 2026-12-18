import 'dart:io';

import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/repositories/book_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late String dbPath;
  late Directory tempDir;
  late BookRepository repository;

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
    repository = BookRepository();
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
}
