import 'package:book_manager/database/database_helper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// v5 時点のスキーマ（読書記録テーブル追加前）
Future<void> _createV5Schema(Database db, int version) async {
  await db.execute('''
    CREATE TABLE books (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      author TEXT,
      isbn TEXT,
      cover_url TEXT,
      memo TEXT,
      status INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL,
      started_at INTEGER,
      completed_at INTEGER,
      rating INTEGER
    )
  ''');
  await db.execute('''
    CREATE TABLE reading_histories (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      book_id TEXT NOT NULL,
      started_at INTEGER,
      completed_at INTEGER,
      FOREIGN KEY (book_id) REFERENCES books (id) ON DELETE CASCADE
    )
  ''');
  await db.execute('''
    CREATE TABLE book_memos (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      book_id TEXT NOT NULL,
      type INTEGER NOT NULL DEFAULT 0,
      content TEXT NOT NULL,
      page INTEGER,
      section TEXT,
      is_completed INTEGER,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      FOREIGN KEY (book_id) REFERENCES books (id) ON DELETE CASCADE
    )
  ''');
}

Map<String, Object?> _bookRow(String id) {
  return {'id': id, 'title': id, 'status': 0, 'created_at': 0};
}

void main() {
  late String dbPath;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await DatabaseHelper.resetForTest();
    dbPath = join(await getDatabasesPath(), 'book_manager.db');
    await deleteDatabase(dbPath);
  });

  tearDown(() async {
    await DatabaseHelper.resetForTest();
    await deleteDatabase(dbPath);
  });

  test('新規作成時に reading_logs テーブルが作られる', () async {
    final db = await DatabaseHelper().database;

    expect(await db.getVersion(), 6);
    final tables = await db.query(
      'sqlite_master',
      where: 'type = ? AND name = ?',
      whereArgs: ['table', DatabaseHelper.readingLogsTable],
    );
    expect(tables, hasLength(1));
  });

  test('v5 から v6 へのマイグレーションで既存データを残したまま reading_logs が追加される', () async {
    final v5 = await openDatabase(
      dbPath,
      version: 5,
      onCreate: _createV5Schema,
    );
    await v5.insert('books', {..._bookRow('book-1'), 'rating': 4});
    await v5.close();

    final helper = DatabaseHelper();
    final db = await helper.database;

    expect(await db.getVersion(), 6);
    final book = await helper.queryById('book-1');
    expect(book?['rating'], 4);

    final id = await helper.insertReadingLog({
      'date': DateTime(2026, 3).millisecondsSinceEpoch,
      'book_id': 'book-1',
      'created_at': 0,
    });
    expect(id, greaterThan(0));
  });

  test('本を削除しても読書記録は残り、book_id が NULL になる', () async {
    final helper = DatabaseHelper();
    await helper.insert(_bookRow('book-1'));
    final date = DateTime(2026, 3).millisecondsSinceEpoch;
    await helper.insertReadingLog({
      'date': date,
      'book_id': 'book-1',
      'created_at': 0,
    });

    await helper.delete('book-1');

    final logs = await helper.queryReadingLogsByDateRange(date, date + 1);
    expect(logs, hasLength(1));
    expect(logs.single['book_id'], isNull);
  });

  test('日付範囲の取得は start 以上 end 未満、日付一覧は重複なしで新しい順', () async {
    final helper = DatabaseHelper();
    final mar1 = DateTime(2026, 3).millisecondsSinceEpoch;
    final mar2 = DateTime(2026, 3, 2).millisecondsSinceEpoch;
    final apr1 = DateTime(2026, 4).millisecondsSinceEpoch;
    for (final date in [mar1, mar1, mar2, apr1]) {
      await helper.insertReadingLog({'date': date, 'created_at': 0});
    }

    final march = await helper.queryReadingLogsByDateRange(mar1, apr1);
    expect(march.map((row) => row['date']), [mar1, mar1, mar2]);

    expect(await helper.queryDistinctReadingLogDates(), [apr1, mar2, mar1]);
  });
}
