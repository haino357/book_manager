import 'dart:io';

import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/purchase_info.dart';
import 'package:book_manager/repositories/book_repository.dart';
import 'package:book_manager/repositories/purchase_info_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late String dbPath;
  late Directory tempDir;
  late BookRepository bookRepository;
  late PurchaseInfoRepository repository;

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
    bookRepository = BookRepository();
    repository = PurchaseInfoRepository();
  });

  tearDown(() async {
    await DatabaseHelper.resetForTest();
    await deleteDatabase(dbPath);
  });

  test('1冊に複数の購入情報を保存し、購入日の古い順（日付なしは最後）で取得する', () async {
    final book = await bookRepository.addBook(title: 'こころ', author: '夏目漱石');

    await repository.addPurchaseInfo(
      bookId: book.id,
      draft: const PurchaseInfoDraft(format: BookFormat.audiobook),
    );
    await repository.addPurchaseInfo(
      bookId: book.id,
      draft: PurchaseInfoDraft(
        format: BookFormat.ebook,
        platform: BookPlatform.kindle,
        subscription: SubscriptionService.kindlePlus,
        purchasedAt: DateTime(2026, 1, 10),
      ),
    );
    await repository.addPurchaseInfo(
      bookId: book.id,
      draft: PurchaseInfoDraft(
        platform: BookPlatform.amazon,
        purchasedAt: DateTime(2025, 6, 15),
        price: 1980,
      ),
    );

    final purchases = await repository.getPurchaseInfosByBookId(book.id);

    expect(purchases.map((p) => p.format), [
      BookFormat.paper,
      BookFormat.ebook,
      BookFormat.audiobook,
    ]);
    expect(purchases.first.price, 1980);
    expect(purchases[1].subscription, SubscriptionService.kindlePlus);
  });

  test('全ての購入情報を、本ごとに購入日の古い順でまとめて取得する', () async {
    final kokoro = await bookRepository.addBook(title: 'こころ', author: '夏目漱石');
    final sanshiro = await bookRepository.addBook(title: '三四郎', author: '夏目漱石');
    await bookRepository.addBook(title: '購入情報なし', author: '');
    await repository.addPurchaseInfo(
      bookId: kokoro.id,
      draft: PurchaseInfoDraft(purchasedAt: DateTime(2026, 3), price: 700),
    );
    await repository.addPurchaseInfo(
      bookId: kokoro.id,
      draft: PurchaseInfoDraft(purchasedAt: DateTime(2025, 3), price: 500),
    );
    await repository.addPurchaseInfo(
      bookId: sanshiro.id,
      draft: const PurchaseInfoDraft(price: 600),
    );

    final byBook = await repository.getAllPurchaseInfosByBook();

    expect(byBook.keys, unorderedEquals([kokoro.id, sanshiro.id]));
    expect(byBook[kokoro.id]!.map((p) => p.price), [500, 700]);
    expect(byBook[sanshiro.id]!.single.price, 600);
  });

  test('購入情報を更新・削除できる', () async {
    final book = await bookRepository.addBook(title: 'こころ', author: '夏目漱石');
    final added = await repository.addPurchaseInfo(
      bookId: book.id,
      draft: const PurchaseInfoDraft(platform: BookPlatform.bookstore),
    );

    await repository.updatePurchaseInfo(
      added,
      added.toDraft().copyWith(price: 500, note: '中古で購入'),
    );
    final updated = (await repository.getPurchaseInfosByBookId(book.id)).single;
    expect(updated.price, 500);
    expect(updated.note, '中古で購入');

    await repository.deletePurchaseInfo(added.id);
    expect(await repository.getPurchaseInfosByBookId(book.id), isEmpty);
  });

  test('本を削除すると購入情報も削除される', () async {
    final book = await bookRepository.addBook(title: 'こころ', author: '夏目漱石');
    await repository.addPurchaseInfo(
      bookId: book.id,
      draft: const PurchaseInfoDraft(),
    );

    await bookRepository.deleteBook(book.id);

    expect(await repository.getPurchaseInfosByBookId(book.id), isEmpty);
  });
}
