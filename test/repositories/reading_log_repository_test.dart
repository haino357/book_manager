import 'dart:io';

import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/repositories/reading_log_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late String dbPath;
  late Directory tempDir;
  late ReadingLogRepository repository;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // テストファイルは並列実行されるため、ファイルごとに別のディレクトリを使う
    tempDir = await Directory.systemTemp.createTemp('reading_log_repo_test');
    await databaseFactory.setDatabasesPath(tempDir.path);
  });

  tearDownAll(() async {
    await tempDir.delete(recursive: true);
  });

  setUp(() async {
    await DatabaseHelper.resetForTest();
    dbPath = join(await getDatabasesPath(), 'book_manager.db');
    await deleteDatabase(dbPath);
    repository = ReadingLogRepository();
    await DatabaseHelper().insert({
      'id': 'book-1',
      'title': 'こころ',
      'status': 0,
      'created_at': 0,
    });
  });

  tearDown(() async {
    await DatabaseHelper.resetForTest();
    await deleteDatabase(dbPath);
  });

  test('同じ日・同じ本の記録は1件だけ（時刻が違っても同じ日とみなす）', () async {
    await repository.addLog(date: DateTime(2026, 3, 1, 9), bookId: 'book-1');

    await expectLater(
      repository.addLog(date: DateTime(2026, 3, 1, 21), bookId: 'book-1'),
      throwsA(
        isA<DuplicateReadingLogException>()
            .having((e) => e.date, 'date', DateTime(2026, 3))
            .having((e) => e.bookId, 'bookId', 'book-1'),
      ),
    );
    expect(await repository.getLogsByMonth(2026, 3), hasLength(1));
  });

  test('本の指定なしの記録も、同じ日には1件だけ', () async {
    await repository.addLog(date: DateTime(2026, 3));

    await expectLater(
      repository.addLog(date: DateTime(2026, 3)),
      throwsA(isA<DuplicateReadingLogException>()),
    );
  });

  test('同じ日でも別の本・本の指定なしなら、別の日なら同じ本でも記録できる', () async {
    await repository.addLog(date: DateTime(2026, 3), bookId: 'book-1');
    await repository.addLog(date: DateTime(2026, 3));
    await repository.addLog(date: DateTime(2026, 3, 2), bookId: 'book-1');

    final logs = await repository.getLogsByMonth(2026, 3);
    expect(logs.map((log) => (log.date.day, log.bookId)), [
      (1, 'book-1'),
      (1, null),
      (2, 'book-1'),
    ]);
  });
}
