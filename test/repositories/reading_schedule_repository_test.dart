import 'dart:io';

import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/reading_schedule.dart';
import 'package:book_manager/providers/clock_provider.dart';
import 'package:book_manager/providers/reading_schedule_provider.dart';
import 'package:book_manager/repositories/book_repository.dart';
import 'package:book_manager/repositories/reading_schedule_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late String dbPath;
  late Directory tempDir;
  late ReadingScheduleRepository repository;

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
    repository = ReadingScheduleRepository();
  });

  tearDown(() async {
    await DatabaseHelper.resetForTest();
    await deleteDatabase(dbPath);
  });

  ReadingSchedule schedule({
    String title = '朝の読書',
    int hour = 7,
    Set<int> weekdays = ReadingSchedule.everyDay,
    DateTime? date,
    String? bookId,
    int? durationMinutes,
  }) => ReadingSchedule(
    title: title,
    hour: hour,
    minute: 30,
    weekdays: date == null ? weekdays : const {},
    date: date,
    bookId: bookId,
    durationMinutes: durationMinutes,
    createdAt: DateTime(2026, 12),
  );

  test('保存した内容を、時刻の早い順に取得する', () async {
    await repository.add(schedule(title: '夜', hour: 22, weekdays: {7, 1}));
    await repository.add(
      schedule(date: DateTime(2026, 12, 25), durationMinutes: 45),
    );

    final [morning, night] = await repository.getAll();
    expect(morning.title, '朝の読書');
    expect(morning.isRepeating, isFalse);
    expect(morning.date, DateTime(2026, 12, 25));
    expect(morning.durationMinutes, 45);
    expect(morning.isEnabled, isTrue);
    expect(night.title, '夜');
    expect(night.weekdays, {1, 7});
    expect(night.date, isNull);
  });

  test('更新・オフ・削除ができる', () async {
    final saved = await repository.add(schedule());

    await repository.update(saved.copyWith(title: '朝活', durationMinutes: 10));
    await repository.setEnabled(saved.id, enabled: false);
    final updated = (await repository.getAll()).single;
    expect(updated.title, '朝活');
    expect(updated.durationMinutes, 10);
    expect(updated.isEnabled, isFalse);

    await repository.delete(saved.id);
    expect(await repository.getAll(), isEmpty);
  });

  test('本を削除しても、予定は本の指定なしで残る', () async {
    final books = BookRepository();
    final book = await books.addBook(title: 'こころ', author: '夏目漱石');
    await repository.add(schedule(bookId: book.id));

    await books.deleteBook(book.id);

    expect((await repository.getAll()).single.bookId, isNull);
  });

  test('バックアップに入り、復元できる。予定の無い古いバックアップも読み込める', () async {
    final helper = DatabaseHelper();
    await repository.add(schedule(weekdays: {2, 4}));
    final tables = await helper.queryAllTablesForBackup();
    await repository.delete((await repository.getAll()).single.id);

    await helper.replaceAllTablesFromBackup(tables);
    expect((await repository.getAll()).single.weekdays, {2, 4});

    tables.remove(DatabaseHelper.readingSchedulesTable);
    await helper.replaceAllTablesFromBackup(tables);
    expect(await repository.getAll(), isEmpty);
  });

  test('v20 のデータベースを更新すると、本を残したままテーブルを足す', () async {
    final books = BookRepository();
    await books.addBook(title: 'こころ', author: '夏目漱石');
    final db = await DatabaseHelper().database;
    await db.execute('DROP TABLE ${DatabaseHelper.readingSchedulesTable}');
    await db.setVersion(20);
    await DatabaseHelper.resetForTest();

    await repository.add(schedule());

    expect(await repository.getAll(), hasLength(1));
    expect((await books.getAllBooks()).single.title, 'こころ');
  });

  test('予約できる件数を超える予定は保存しない・オンにしない', () async {
    final container = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 22, 12)),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(readingSchedulesProvider.notifier);
    Future<List<ReadingSchedule>> all() =>
        container.read(readingSchedulesProvider.future);
    // 5件 × 6 = 30件
    for (var i = 0; i < 6; i++) {
      await notifier.save(schedule(weekdays: ReadingSchedule.workdays));
    }

    await expectLater(
      notifier.save(schedule(weekdays: {1, 2, 3})),
      throwsA(isA<ReadingScheduleLimitException>()),
    );
    expect(await all(), hasLength(6));

    // 1つオフにすれば入る。オフにした予定は、戻せなくなる
    final first = (await all()).first;
    await notifier.setEnabled(first, enabled: false);
    await notifier.save(schedule(weekdays: {1, 2, 3}));
    await expectLater(
      notifier.setEnabled((await all()).first, enabled: true),
      throwsA(isA<ReadingScheduleLimitException>()),
    );
    // 自分の分は二重に数えない
    final last = (await all()).last;
    await notifier.save(last.copyWith(weekdays: {1, 2, 3, 4, 5, 6}));
    expect((await all()).last.weekdays, hasLength(6));
  });
}
