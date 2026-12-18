import 'dart:io';

import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/providers/auto_reading_log_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/repositories/reading_log_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:path/path.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;
  late String dbPath;
  late ProviderContainer container;
  final repository = ReadingLogRepository();

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // テストファイルは並列実行されるため、ファイルごとに別のディレクトリを使う
    tempDir = await Directory.systemTemp.createTemp('auto_reading_log_test');
    await databaseFactory.setDatabasesPath(tempDir.path);
  });

  tearDownAll(() async {
    await tempDir.delete(recursive: true);
  });

  Future<void> setUpContainer({bool? enabled}) async {
    SharedPreferences.setMockInitialValues({'auto_reading_log': ?enabled});
    final preferences = await SharedPreferences.getInstance();
    container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
    );
    addTearDown(container.dispose);
  }

  setUp(() async {
    await DatabaseHelper.resetForTest();
    dbPath = join(await getDatabasesPath(), 'book_manager.db');
    await deleteDatabase(dbPath);
    await setUpContainer();
  });

  tearDown(() async {
    await DatabaseHelper.resetForTest();
    await deleteDatabase(dbPath);
  });

  /// 読書中の本を登録して、本の一覧を読み込んでおく
  Future<Book> addReadingBook({DateTime? startedAt}) async {
    final notifier = container.read(booksProvider.notifier);
    await container.read(booksProvider.future);
    final book = await notifier.addBook(
      title: 'こころ',
      author: '夏目漱石',
      status: ReadingStatus.reading,
      startedAt: startedAt ?? DateTime(2026, 12),
      totalPages: 300,
    );
    await container.read(booksProvider.future);
    return book;
  }

  Future<List<ReadingLog>> allLogs() =>
      repository.getLogsByDateRange(DateTime(2000), DateTime(2100));

  DateTime today() => ReadingLog.normalizeDate(DateTime.now());

  test('登録では付けず、読んだページを増やすと今日に自動の記録を1件だけ付ける', () async {
    final book = await addReadingBook();
    expect(await allLogs(), isEmpty);

    final notifier = container.read(booksProvider.notifier);
    await notifier.updateBook(book.copyWith(currentPage: 50));
    await container.read(booksProvider.future);
    final updated = container.read(booksProvider).requireValue.single;
    await notifier.updateBook(updated.copyWith(currentPage: 80));

    final logs = await allLogs();
    expect(logs, hasLength(1));
    expect(logs.single.date, today());
    expect(logs.single.bookId, book.id);
    expect(logs.single.source, ReadingLogSource.auto);
    final event = container.read(autoReadingLogEventProvider);
    expect(event?.logs.single.id, logs.single.id);
  });

  test('手で付けた記録がある日は自動では付けない', () async {
    final book = await addReadingBook();
    await repository.addLog(date: DateTime.now(), bookId: book.id);

    await container
        .read(booksProvider.notifier)
        .updateBook(book.copyWith(currentPage: 50));

    final logs = await allLogs();
    expect(logs.single.source, ReadingLogSource.manual);
    expect(container.read(autoReadingLogEventProvider), isNull);
  });

  test('読了にすると読了日に付き、読了日を変えると自動の記録だけが移る', () async {
    final book = await addReadingBook();
    final notifier = container.read(booksProvider.notifier);

    await notifier.updateBook(
      book.copyWith(
        status: ReadingStatus.completed,
        completedAt: DateTime(2026, 12, 10),
      ),
    );
    expect((await allLogs()).map((l) => l.date), [DateTime(2026, 12, 10)]);

    // 12/10 に手で付けた記録も足しておく（本の指定なし）
    await repository.addLog(date: DateTime(2026, 12, 10));
    await container.read(booksProvider.future);
    final completed = container.read(booksProvider).requireValue.single;
    await notifier.updateBook(
      completed.copyWith(completedAt: DateTime(2026, 12, 12)),
    );

    final logs = await allLogs();
    expect(
      logs.map((l) => (l.date, l.bookId, l.source)),
      unorderedEquals([
        (DateTime(2026, 12, 10), null, ReadingLogSource.manual),
        (DateTime(2026, 12, 12), book.id, ReadingLogSource.auto),
      ]),
    );
  });

  test('ステータスを読書中にすると読書開始日に付ける（リポジトリが入れた日）', () async {
    final notifier = container.read(booksProvider.notifier);
    await container.read(booksProvider.future);
    final book = await notifier.addBook(title: '本', author: '');
    await container.read(booksProvider.future);

    await notifier.updateBookStatus(book.id, ReadingStatus.reading);

    expect((await allLogs()).single.date, today());
  });

  test('「取り消す」で自動の記録を消す', () async {
    final book = await addReadingBook();
    await container
        .read(booksProvider.notifier)
        .updateBook(book.copyWith(currentPage: 50));
    final event = container.read(autoReadingLogEventProvider)!;

    await container.read(autoReadingLoggerProvider).undo(event);

    expect(await allLogs(), isEmpty);
  });

  test('設定がオフなら付けない', () async {
    await setUpContainer(enabled: false);
    final book = await addReadingBook();

    await container
        .read(booksProvider.notifier)
        .updateBook(book.copyWith(currentPage: 50));

    expect(await allLogs(), isEmpty);
  });

  test('設定は保存され、初期値はオン', () async {
    expect(container.read(autoReadingLogEnabledProvider), isTrue);
    await container
        .read(autoReadingLogEnabledProvider.notifier)
        .setEnabled(enabled: false);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('auto_reading_log'), isFalse);
  });
}
