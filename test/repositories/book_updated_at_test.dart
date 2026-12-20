import 'dart:io';

import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/book_memo.dart';
import 'package:book_manager/models/purchase_info.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/repositories/book_memo_repository.dart';
import 'package:book_manager/repositories/book_repository.dart';
import 'package:book_manager/repositories/purchase_info_repository.dart';
import 'package:book_manager/repositories/reading_log_repository.dart';
import 'package:book_manager/repositories/tag_repository.dart';
import 'package:book_manager/services/image_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// 本の更新日時（本棚の「更新日」の並び替え）を、どの操作で変えるか・変えないか
void main() {
  late String dbPath;
  late Directory tempDir;
  late DatabaseHelper helper;
  late BookRepository books;
  late Book book;

  /// 操作の前に、更新日時をずっと前にしておく
  final longAgo = DateTime(2000);

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('book_updated_at_test');
    await databaseFactory.setDatabasesPath(tempDir.path);
  });

  tearDownAll(() async {
    await tempDir.delete(recursive: true);
  });

  setUp(() async {
    await DatabaseHelper.resetForTest();
    dbPath = join(await getDatabasesPath(), 'book_manager.db');
    await deleteDatabase(dbPath);
    helper = DatabaseHelper();
    books = BookRepository();
    book = await books.addBook(title: 'こころ', author: '夏目漱石');
    await helper.touchBook(book.id, longAgo);
  });

  tearDown(() async {
    await DatabaseHelper.resetForTest();
    await deleteDatabase(dbPath);
  });

  Future<DateTime> updatedAt() async =>
      (await books.getBookById(book.id))!.updatedAt;

  Future<void> expectTouched() async =>
      expect((await updatedAt()).isAfter(longAgo), isTrue);

  Future<void> expectNotTouched() async => expect(await updatedAt(), longAgo);

  test('登録した本の更新日時は登録日時', () async {
    final added = await books.addBook(title: '三四郎', author: '');
    expect(added.updatedAt, added.createdAt);
    // DB にはミリ秒で入る
    expect(
      (await books.getBookById(added.id))!.updatedAt.millisecondsSinceEpoch,
      added.createdAt.millisecondsSinceEpoch,
    );
  });

  group('変える', () {
    test('本の情報の編集・ステータスの変更・読んだページ・評価', () async {
      final current = (await books.getBookById(book.id))!;
      await books.updateBook(current.copyWith(title: '新しいタイトル'));
      await expectTouched();

      await helper.touchBook(book.id, longAgo);
      await books.updateBook(
        current.copyWith(status: ReadingStatus.reading, currentPage: 10),
      );
      await expectTouched();
    });

    test('メモの追加・編集・削除', () async {
      // メモを消すと画像の片付けもするので、画像の置き場所を一時フォルダにする
      final imageBase = await tempDir.createTemp('images');
      final memos = BookMemoRepository(
        imageStorage: MemoImageStorage(baseDirectory: () async => imageBase),
      );
      final memo = await memos.addMemo(
        bookId: book.id,
        type: MemoType.note,
        content: 'メモ',
      );
      await expectTouched();

      await helper.touchBook(book.id, longAgo);
      await memos.updateMemo(memo.copyWith(content: '直した'));
      await expectTouched();

      await helper.touchBook(book.id, longAgo);
      await memos.deleteMemo(memo.id);
      await expectTouched();
    });

    test('購入情報の追加・編集・削除', () async {
      final purchases = PurchaseInfoRepository();
      final purchase = await purchases.addPurchaseInfo(
        bookId: book.id,
        draft: const PurchaseInfoDraft(price: 990),
      );
      await expectTouched();

      await helper.touchBook(book.id, longAgo);
      await purchases.updatePurchaseInfo(
        purchase,
        const PurchaseInfoDraft(price: 1200),
      );
      await expectTouched();

      await helper.touchBook(book.id, longAgo);
      await purchases.deletePurchaseInfo(purchase.id);
      await expectTouched();
    });

    test('本のタグの付け外し（1冊ずつ）', () async {
      final tags = TagRepository();
      final tag = await tags.addTag('小説');
      await tags.setBookTags(book.id, [tag.id]);
      await expectTouched();
    });

    test('読書カレンダーへの記録（手で・自動で）', () async {
      final logs = ReadingLogRepository();
      await logs.addLog(date: DateTime(2026, 12, 3), bookId: book.id);
      await expectTouched();

      await helper.touchBook(book.id, longAgo);
      await logs.addAutoLog(date: DateTime(2026, 12, 2), bookId: book.id);
      await expectTouched();
    });
  });

  group('変えない', () {
    test('お気に入りの付け外し', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final current = (await books.getBookById(book.id))!;

      await container.read(booksProvider.notifier).toggleFavorite(current);

      expect((await books.getBookById(book.id))!.isFavorite, isTrue);
      await expectNotTouched();
    });

    test('シリーズのタグのまとめての付け外し', () async {
      final tags = TagRepository();
      final tag = await tags.addTag('シリーズ');
      await tags.updateTagsOfBooks(bookIds: [book.id], add: [tag.id]);
      await expectNotTouched();
    });

    test('本を指定しない読書記録', () async {
      await ReadingLogRepository().addLog(date: DateTime(2026, 12, 3));
      await expectNotTouched();
    });
  });
}
