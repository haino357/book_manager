import 'dart:io';

import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/providers/auto_reading_log_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/repositories/reading_log_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:path/path.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

  group('読んだページ数', () {
    /// 保存済みの本を [change] で変えて更新する
    Future<void> update(Book Function(Book book) change) async {
      final book = (await container.read(booksProvider.future)).single;
      await container.read(booksProvider.notifier).updateBook(change(book));
    }

    Future<Map<DateTime, int?>> pagesByDate() async => {
      for (final log in await allLogs()) log.date: log.pages,
    };

    final day = DateTime(2026, 12, 10);

    test('同じ日に増やした分を足し、減らした分は引く（0 より小さくしない）', () async {
      await addReadingBook();
      await update((b) => b.copyWith(currentPage: 100));
      // 前から読んでいた本に初めて入れたページは数えない
      expect(await pagesByDate(), {today(): null});

      await update((b) => b.copyWith(currentPage: 120));
      await update((b) => b.copyWith(currentPage: 150));
      expect(await pagesByDate(), {today(): 50});

      await update((b) => b.copyWith(currentPage: 130));
      expect(await pagesByDate(), {today(): 30});

      await update((b) => b.copyWith(currentPage: 10));
      expect(await pagesByDate(), {today(): 0});
    });

    test('更新・取り消しのたびに、統計の1年分のまとめも読み直す', () async {
      await addReadingBook(startedAt: DateTime.now());
      final subscription = container.listen(
        readingActivityProvider,
        (previous, next) {},
      );
      addTearDown(subscription.close);
      Future<(int, int)> summary() async {
        final activity = await container.read(readingActivityProvider.future);
        return (activity.readingDays, activity.totalPages);
      }

      expect(await summary(), (0, 0));
      await update((b) => b.copyWith(currentPage: 40));
      expect(await summary(), (1, 40));
      await update((b) => b.copyWith(currentPage: 65));
      expect(await summary(), (1, 65));

      final event = container.read(autoReadingLogEventProvider)!;
      await container.read(autoReadingLoggerProvider).undo(event);
      expect(await summary(), (0, 0));
    });

    test('本の一覧を読み直す前に続けて更新しても、二重に数えない', () async {
      final book = await addReadingBook(startedAt: DateTime.now());
      final notifier = container.read(booksProvider.notifier);

      await notifier.updateBook(book.copyWith(currentPage: 50));
      await notifier.updateBook(book.copyWith(currentPage: 80));

      expect(await pagesByDate(), {today(): 80});
    });

    test('ページを減らしただけの日には、記録を付けない', () async {
      final book = await addReadingBook();
      await DatabaseHelper().update(book.copyWith(currentPage: 50).toMap());
      container.invalidate(booksProvider);

      await update((b) => b.copyWith(currentPage: 40));

      expect(await allLogs(), isEmpty);
    });

    test('手で付けた記録がある日は、その記録に足す', () async {
      final book = await addReadingBook(startedAt: DateTime.now());
      await repository.addLog(date: DateTime.now(), bookId: book.id);

      await update((b) => b.copyWith(currentPage: 30));

      final log = (await allLogs()).single;
      expect(log.source, ReadingLogSource.manual);
      expect(log.pages, 30);
    });

    test('読了にすると残りのページを読了日に足し、読了日を変えると一緒に移る', () async {
      await addReadingBook();
      await update((b) => b.copyWith(currentPage: 100));
      await update(
        (b) => b.copyWith(status: ReadingStatus.completed, completedAt: day),
      );
      expect(await pagesByDate(), {day: 200, today(): null});

      final moved = DateTime(2026, 12, 12);
      await update((b) => b.copyWith(completedAt: moved));
      expect(await pagesByDate(), {moved: 200, today(): null});
    });

    test('移した先の日に記録があれば、そのページ数に足す', () async {
      final book = await addReadingBook();
      final moved = DateTime(2026, 12, 12);
      await repository.addAutoLog(date: moved, bookId: book.id, pages: 5);
      await update((b) => b.copyWith(currentPage: 100));
      await update(
        (b) => b.copyWith(status: ReadingStatus.completed, completedAt: day),
      );
      await update((b) => b.copyWith(completedAt: moved));

      expect(await pagesByDate(), {moved: 205, today(): null});
    });

    test('読書開始日を変えても、ページを読んだ日の記録は残す', () async {
      await addReadingBook(startedAt: DateTime.now());
      await update((b) => b.copyWith(currentPage: 40));
      await update((b) => b.copyWith(startedAt: day));
      expect(await pagesByDate(), {day: null, today(): 40});

      // ページ数の無い、読書開始日だけの記録は今までどおり消える
      final next = DateTime(2026, 12, 11);
      await update((b) => b.copyWith(startedAt: next));
      expect(await pagesByDate(), {next: null, today(): 40});
    });

    test('もう一度読むと前回の分は残り、読み直した分を足していく', () async {
      final book = await addReadingBook();
      await update((b) => b.copyWith(currentPage: 100));
      await update(
        (b) => b.copyWith(status: ReadingStatus.completed, completedAt: day),
      );

      await container.read(booksProvider.notifier).reReadBook(book.id);
      await update((b) => b.copyWith(currentPage: 25));

      expect(await pagesByDate(), {day: 200, today(): 25});
    });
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
    expect(event.logs, hasLength(1));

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
