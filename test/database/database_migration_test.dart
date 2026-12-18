import 'dart:io';

import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/book_memo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// v3 の頃のスキーマ（メモは books.memo の1列だけ）
Future<void> _createV3Schema(Database db, int version) async {
  await db.execute('''
    CREATE TABLE books (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      author TEXT,
      isbn TEXT,
      cover_url TEXT,
      status INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL,
      started_at INTEGER,
      completed_at INTEGER,
      memo TEXT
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
}

void main() {
  late String dbPath;
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // テストファイルは並列実行されるため、ファイルごとに別のディレクトリを使う
    tempDir = await Directory.systemTemp.createTemp('db_migration_test');
    await databaseFactory.setDatabasesPath(tempDir.path);
  });

  tearDownAll(() async {
    await tempDir.delete(recursive: true);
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

  group('v3 から v4（メモのテーブル）', () {
    Future<void> openV3(List<Map<String, Object?>> books) async {
      final v3 = await openDatabase(
        dbPath,
        version: 3,
        onCreate: _createV3Schema,
      );
      for (final book in books) {
        await v3.insert('books', {'status': 0, ...book});
      }
      await v3.close();
    }

    test('book_memos テーブルが作られる', () async {
      await openV3([]);

      final db = await DatabaseHelper().database;

      expect(await db.getVersion(), DatabaseHelper.databaseVersion);
      final columns = await db.rawQuery(
        'PRAGMA table_info(${DatabaseHelper.bookMemosTable})',
      );
      expect(
        columns.map((c) => c['name']),
        containsAll([
          'id',
          'book_id',
          'type',
          'content',
          'page',
          'section',
          'is_completed',
          'created_at',
          'updated_at',
        ]),
      );
    });

    test('books.memo を読書メモとして移し、作成日時は本の登録日時にする', () async {
      await openV3([
        {'id': 'book-1', 'title': 'こころ', 'memo': '先生の手紙', 'created_at': 1000},
      ]);

      final helper = DatabaseHelper();
      final rows = await helper.queryMemosByBookId('book-1');

      final memo = BookMemo.fromMap(rows.single);
      expect(memo.type, MemoType.note);
      expect(memo.content, '先生の手紙');
      expect(memo.createdAt.millisecondsSinceEpoch, 1000);
      expect(memo.page, isNull);
      expect(memo.isCompleted, isNull);
    });

    test('memo が空文字・null の本は移さない', () async {
      await openV3([
        {'id': 'empty', 'title': 'A', 'memo': '', 'created_at': 0},
        {'id': 'null', 'title': 'B', 'memo': null, 'created_at': 0},
        {'id': 'has', 'title': 'C', 'memo': 'あり', 'created_at': 0},
      ]);

      final db = await DatabaseHelper().database;
      final rows = await db.query(DatabaseHelper.bookMemosTable);

      expect(rows.map((r) => r['book_id']), ['has']);
    });
  });
}
