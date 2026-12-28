import 'dart:io';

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
  late Directory tempDir;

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
  });

  tearDown(() async {
    await DatabaseHelper.resetForTest();
    await deleteDatabase(dbPath);
  });

  test('新規作成時に reading_logs テーブルと price・is_favorite カラムが作られる', () async {
    final db = await DatabaseHelper().database;

    expect(await db.getVersion(), DatabaseHelper.databaseVersion);
    final columns = await db.rawQuery('PRAGMA table_info(books)');
    expect(
      columns.map((c) => c['name']),
      containsAll(['price', 'is_favorite']),
    );
    final tables = await db.query(
      'sqlite_master',
      where: 'type = ? AND name = ?',
      whereArgs: ['table', DatabaseHelper.readingLogsTable],
    );
    expect(tables, hasLength(1));
  });

  test('v5 から最新へのマイグレーションで既存データを残したまま reading_logs が追加される', () async {
    final v5 = await openDatabase(
      dbPath,
      version: 5,
      onCreate: _createV5Schema,
    );
    await v5.insert('books', {..._bookRow('book-1'), 'rating': 4});
    await v5.close();

    final helper = DatabaseHelper();
    final db = await helper.database;

    expect(await db.getVersion(), DatabaseHelper.databaseVersion);
    final book = await helper.queryById('book-1');
    expect(book?['rating'], 4);

    final id = await helper.insertReadingLog({
      'date': DateTime(2026, 3).millisecondsSinceEpoch,
      'book_id': 'book-1',
      'created_at': 0,
    });
    expect(id, greaterThan(0));
  });

  test('v6 からのマイグレーションで price カラムが追加され、旧「未読」が積読に移る', () async {
    final v6 = await openDatabase(
      dbPath,
      version: 6,
      onCreate: (db, version) async {
        await _createV5Schema(db, version);
        await db.execute('''
          CREATE TABLE reading_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            date INTEGER NOT NULL,
            book_id TEXT,
            created_at INTEGER NOT NULL,
            FOREIGN KEY (book_id) REFERENCES books (id) ON DELETE SET NULL
          )
        ''');
      },
    );
    await v6.insert('books', {..._bookRow('book-1'), 'status': 2});
    await v6.insert('books', {..._bookRow('unread'), 'status': 0});
    await v6.insert('books', {..._bookRow('reading'), 'status': 1});
    await v6.close();

    final helper = DatabaseHelper();
    final db = await helper.database;

    expect(await db.getVersion(), DatabaseHelper.databaseVersion);
    final existing = await helper.queryById('book-1');
    expect(existing?['status'], 2);
    expect(existing?['price'], isNull);
    // 旧「未読」（0）は積読（3）に移り、それ以外のステータスは変わらない
    expect((await helper.queryById('unread'))?['status'], 3);
    expect((await helper.queryById('reading'))?['status'], 1);

    await helper.update({..._bookRow('book-1'), 'status': 3, 'price': 1980});
    final updated = await helper.queryById('book-1');
    expect(updated?['status'], 3);
    expect(updated?['price'], 1980);
  });

  test('v7 から v8 へのマイグレーションで既存の本はお気に入りでない状態になる', () async {
    final v7 = await openDatabase(
      dbPath,
      version: 7,
      onCreate: (db, version) async {
        await _createV5Schema(db, version);
        await db.execute('ALTER TABLE books ADD COLUMN price INTEGER');
        await db.execute('''
          CREATE TABLE reading_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            date INTEGER NOT NULL,
            book_id TEXT,
            created_at INTEGER NOT NULL,
            FOREIGN KEY (book_id) REFERENCES books (id) ON DELETE SET NULL
          )
        ''');
      },
    );
    await v7.insert('books', {
      ..._bookRow('book-1'),
      'status': 3,
      'price': 980,
    });
    await v7.close();

    final helper = DatabaseHelper();
    final book = await helper.queryById('book-1');

    expect(book?['is_favorite'], 0);
    expect(book?['status'], 3);
    expect(book?['price'], 980);

    await helper.update({...book!, 'is_favorite': 1});
    expect((await helper.queryById('book-1'))?['is_favorite'], 1);
  });

  test('v8 から v9 へのマイグレーションで購入情報テーブルが追加される', () async {
    final v8 = await openDatabase(
      dbPath,
      version: 8,
      onCreate: (db, version) async {
        await _createV5Schema(db, version);
        await db.execute('ALTER TABLE books ADD COLUMN price INTEGER');
        await db.execute(
          'ALTER TABLE books ADD COLUMN is_favorite INTEGER NOT NULL DEFAULT 0',
        );
        await db.execute('''
          CREATE TABLE reading_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            date INTEGER NOT NULL,
            book_id TEXT,
            created_at INTEGER NOT NULL,
            FOREIGN KEY (book_id) REFERENCES books (id) ON DELETE SET NULL
          )
        ''');
      },
    );
    await v8.insert('books', {..._bookRow('book-1'), 'is_favorite': 1});
    await v8.close();

    final helper = DatabaseHelper();
    final db = await helper.database;
    expect(await db.getVersion(), DatabaseHelper.databaseVersion);
    expect((await helper.queryById('book-1'))?['is_favorite'], 1);

    await helper.insertPurchaseInfo({'book_id': 'book-1', 'format': 1});
    final purchases = await helper.queryPurchaseInfosByBookId('book-1');
    expect(purchases.single['format'], 1);
    expect(purchases.single['subscription'], 0);
  });

  test('v9 から v10 へのマイグレーションでタグのテーブルが追加される', () async {
    final v9 = await openDatabase(
      dbPath,
      version: 9,
      onCreate: (db, version) async {
        await _createV5Schema(db, version);
        await db.execute('ALTER TABLE books ADD COLUMN price INTEGER');
        await db.execute(
          'ALTER TABLE books ADD COLUMN is_favorite INTEGER NOT NULL DEFAULT 0',
        );
      },
    );
    await v9.insert('books', _bookRow('book-1'));
    await v9.close();

    final helper = DatabaseHelper();
    final db = await helper.database;
    expect(await db.getVersion(), DatabaseHelper.databaseVersion);
    expect(await helper.queryById('book-1'), isNotNull);

    final tagId = await helper.insertTag({'name': '小説', 'created_at': 0});
    await helper.replaceBookTags('book-1', [tagId]);
    final tags = await helper.queryAllTagsWithBookCount();
    expect(tags.single['name'], '小説');
    expect(tags.single['book_count'], 1);
  });

  test('v10 から v11 へのマイグレーションで本にページ数の列が追加される', () async {
    final v10 = await openDatabase(
      dbPath,
      version: 10,
      onCreate: (db, version) async {
        await _createV5Schema(db, version);
        await db.execute('ALTER TABLE books ADD COLUMN price INTEGER');
        await db.execute(
          'ALTER TABLE books ADD COLUMN is_favorite INTEGER NOT NULL DEFAULT 0',
        );
      },
    );
    await v10.insert('books', {..._bookRow('book-1'), 'price': 990});
    await v10.close();

    final helper = DatabaseHelper();
    final db = await helper.database;
    expect(await db.getVersion(), DatabaseHelper.databaseVersion);
    final book = await helper.queryById('book-1');
    expect(book?['price'], 990);
    expect(book?['total_pages'], isNull);
    expect(book?['current_page'], isNull);

    await helper.update({...book!, 'total_pages': 320, 'current_page': 120});
    final updated = await helper.queryById('book-1');
    expect(updated?['total_pages'], 320);
    expect(updated?['current_page'], 120);
  });

  test('v12 から v13 へのマイグレーションで本にシリーズ名・巻数の列が追加される', () async {
    final helper = DatabaseHelper();
    await helper.insert(_bookRow('book-1'));
    // 最新の DB から列を消して v12 の形にする
    final db = await helper.database;
    await db.execute('ALTER TABLE books DROP COLUMN series_title');
    await db.execute('ALTER TABLE books DROP COLUMN volume_number');
    await db.setVersion(12);
    await DatabaseHelper.resetForTest();

    final reopened = DatabaseHelper();
    final upgraded = await reopened.database;
    expect(await upgraded.getVersion(), DatabaseHelper.databaseVersion);
    final book = await reopened.queryById('book-1');
    expect(book?['title'], 'book-1');
    expect(book?['series_title'], isNull);
    expect(book?['volume_number'], isNull);

    await reopened.update({
      ...book!,
      'series_title': 'ONE PIECE',
      'volume_number': 1.5,
    });
    final updated = await reopened.queryById('book-1');
    expect(updated?['series_title'], 'ONE PIECE');
    expect(updated?['volume_number'], 1.5);
  });

  test('v13 から v14 へのマイグレーションで、今までの読書記録は手で付けた記録になる', () async {
    final helper = DatabaseHelper();
    final db = await helper.database;
    await db.execute('ALTER TABLE reading_logs DROP COLUMN source');
    await db.insert('reading_logs', {'date': 0, 'created_at': 0});
    await db.setVersion(13);
    await DatabaseHelper.resetForTest();

    final reopened = DatabaseHelper();
    final upgraded = await reopened.database;
    expect(await upgraded.getVersion(), DatabaseHelper.databaseVersion);
    final rows = await upgraded.query('reading_logs');
    expect(rows.single['source'], 0);
  });

  test('v21 から v22 へのマイグレーションで、今までの読書記録はページ数なしになる', () async {
    final helper = DatabaseHelper();
    final db = await helper.database;
    await db.execute('ALTER TABLE reading_logs DROP COLUMN pages');
    await db.insert('reading_logs', {'date': 5, 'created_at': 6, 'source': 1});
    await db.setVersion(21);
    await DatabaseHelper.resetForTest();

    final upgraded = await DatabaseHelper().database;
    expect(await upgraded.getVersion(), DatabaseHelper.databaseVersion);
    final row = (await upgraded.query('reading_logs')).single;
    expect(row['date'], 5);
    expect(row['source'], 1);
    expect(row['pages'], isNull);
  });

  test('v14 から v15 へのマイグレーションでメモにコメントの列が追加され、今の引用はそのまま読める', () async {
    final helper = DatabaseHelper();
    await helper.insert(_bookRow('book-1'));
    // 最新の DB から列を消して v14 の形にする
    final db = await helper.database;
    await db.execute('ALTER TABLE book_memos DROP COLUMN comment');
    await db.insert('book_memos', {
      'book_id': 'book-1',
      'type': 1,
      'content': '向上心のないものは馬鹿だ',
      'page': 123,
      'created_at': 0,
      'updated_at': 0,
    });
    await db.setVersion(14);
    await DatabaseHelper.resetForTest();

    final reopened = DatabaseHelper();
    final upgraded = await reopened.database;
    expect(await upgraded.getVersion(), DatabaseHelper.databaseVersion);
    final memo = (await reopened.queryMemosByBookId('book-1')).single;
    expect(memo['content'], '向上心のないものは馬鹿だ');
    expect(memo['page'], 123);
    expect(memo['comment'], isNull);

    await reopened.updateMemo({...memo, 'comment': '自分の考え'});
    final updated = (await reopened.queryMemosByBookId('book-1')).single;
    expect(updated['comment'], '自分の考え');
  });

  test('v18 から v19 へのマイグレーションで「次に読む」の列が追加され、今の本はどれも入っていない', () async {
    final helper = DatabaseHelper();
    await helper.insert(_bookRow('book-1'));
    // 最新の DB から列を消して v18 の形にする
    final db = await helper.database;
    await db.execute('ALTER TABLE books DROP COLUMN next_order');
    await db.setVersion(18);
    await DatabaseHelper.resetForTest();

    final reopened = DatabaseHelper();
    final upgraded = await reopened.database;
    expect(await upgraded.getVersion(), DatabaseHelper.databaseVersion);
    expect((await reopened.queryById('book-1'))!['next_order'], isNull);

    await reopened.addToNextToRead('book-1');
    expect((await reopened.queryById('book-1'))!['next_order'], 1);
  });

  test('v19 から v20 へのマイグレーションで出版社の列が追加され、今の本は空のまま読める', () async {
    final helper = DatabaseHelper();
    await helper.insert(_bookRow('book-1'));
    // 最新の DB から列を消して v19 の形にする
    final db = await helper.database;
    await db.execute('ALTER TABLE books DROP COLUMN publisher');
    await db.setVersion(19);
    await DatabaseHelper.resetForTest();

    final reopened = DatabaseHelper();
    final upgraded = await reopened.database;
    expect(await upgraded.getVersion(), DatabaseHelper.databaseVersion);
    final book = await reopened.queryById('book-1');
    expect(book?['title'], 'book-1');
    expect(book?['publisher'], isNull);

    await reopened.update({...book!, 'publisher': '岩波書店'});
    expect((await reopened.queryById('book-1'))?['publisher'], '岩波書店');
  });

  test('v17 から v18 へのマイグレーションで更新日時の列が追加され、本でいちばん新しい日時で埋まる', () async {
    final helper = DatabaseHelper();
    // 登録日だけの本
    await helper.insert({..._bookRow('created'), 'created_at': 100});
    // 読了日がいちばん新しい本
    await helper.insert({
      ..._bookRow('completed'),
      'created_at': 100,
      'started_at': 200,
      'completed_at': 300,
    });
    // メモの更新がいちばん新しい本
    await helper.insert({..._bookRow('memo'), 'created_at': 100});
    await helper.insertMemo({
      'book_id': 'memo',
      'content': 'x',
      'created_at': 150,
      'updated_at': 500,
    });
    // 読書記録の日がいちばん新しい本
    await helper.insert({..._bookRow('log'), 'created_at': 100});
    await helper.insertReadingLog({
      'date': 700,
      'book_id': 'log',
      'created_at': 50,
    });
    // 最新の DB から列を消して v17 の形にする
    final db = await helper.database;
    await db.execute('ALTER TABLE books DROP COLUMN updated_at');
    await db.setVersion(17);
    await DatabaseHelper.resetForTest();

    final reopened = DatabaseHelper();
    final upgraded = await reopened.database;
    expect(await upgraded.getVersion(), DatabaseHelper.databaseVersion);
    Future<Object?> updatedAt(String id) async =>
        (await reopened.queryById(id))!['updated_at'];
    expect(await updatedAt('created'), 100);
    expect(await updatedAt('completed'), 300);
    expect(await updatedAt('memo'), 500);
    expect(await updatedAt('log'), 700);
  });

  test('v16 から v17 へのマイグレーションで表紙の写真の列が追加され、今の本はそのまま残る', () async {
    final helper = DatabaseHelper();
    await helper.insert(_bookRow('book-1'));
    // 最新の DB から列を消して v16 の形にする
    final db = await helper.database;
    await db.execute('ALTER TABLE books DROP COLUMN cover_image');
    await db.setVersion(16);
    await DatabaseHelper.resetForTest();

    final reopened = DatabaseHelper();
    final upgraded = await reopened.database;
    expect(await upgraded.getVersion(), DatabaseHelper.databaseVersion);
    expect((await reopened.queryById('book-1'))!['cover_image'], isNull);
    expect(await reopened.queryAllCoverImageFileNames(), isEmpty);

    await reopened.update({..._bookRow('book-1'), 'cover_image': 'c.jpg'});
    expect(await reopened.queryAllCoverImageFileNames(), {'c.jpg'});
  });

  test('v15 から v16 へのマイグレーションでメモの画像のテーブルが追加され、メモを消すと画像の行も消える', () async {
    final helper = DatabaseHelper();
    await helper.insert(_bookRow('book-1'));
    final memoId = await helper.insertMemo({
      'book_id': 'book-1',
      'content': 'メモ',
      'created_at': 0,
      'updated_at': 0,
    });
    // 最新の DB からテーブルを消して v15 の形にする
    final db = await helper.database;
    await db.execute('DROP TABLE memo_images');
    await db.setVersion(15);
    await DatabaseHelper.resetForTest();

    final reopened = DatabaseHelper();
    final upgraded = await reopened.database;
    expect(await upgraded.getVersion(), DatabaseHelper.databaseVersion);
    expect((await reopened.queryMemosByBookId('book-1')).single['id'], memoId);

    await reopened.replaceMemoImages(memoId, ['b.jpg', 'a.jpg'], createdAt: 1);
    final images = await reopened.queryMemoImagesByBookId('book-1');
    expect(images.map((r) => r['path']), ['b.jpg', 'a.jpg']);
    expect(images.map((r) => r['sort_order']), [0, 1]);
    expect(await reopened.queryAllMemoImageFileNames(), {'a.jpg', 'b.jpg'});

    await reopened.deleteMemo(memoId);
    expect(await reopened.queryAllMemoImageFileNames(), isEmpty);
  });

  test('自動の記録を消すときは、手で付けた記録と別の本・別の日の記録を残す', () async {
    final helper = DatabaseHelper();
    await helper.insert(_bookRow('book-1'));
    await helper.insert(_bookRow('book-2'));
    final db = await helper.database;
    for (final (date, bookId, source) in [
      (1, 'book-1', 1),
      (1, 'book-2', 1),
      (2, 'book-1', 1),
      (3, 'book-1', 0),
    ]) {
      await db.insert('reading_logs', {
        'date': date,
        'book_id': bookId,
        'created_at': 0,
        'source': source,
      });
    }

    final deleted = await helper.deleteAutoReadingLogs('book-1', [1, 3]);

    expect(deleted, 1);
    final rows = await db.query('reading_logs', orderBy: 'id');
    expect(rows.map((r) => (r['date'], r['book_id'], r['source'])), [
      (1, 'book-2', 1),
      (2, 'book-1', 1),
      (3, 'book-1', 0),
    ]);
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

  group('読書記録の重複', () {
    final mar1 = DateTime(2026, 3).millisecondsSinceEpoch;
    final mar2 = DateTime(2026, 3, 2).millisecondsSinceEpoch;

    Future<List<Map<String, Object?>>> allLogs(DatabaseHelper helper) async {
      final db = await helper.database;
      return db.query('reading_logs', orderBy: 'id');
    }

    test('同じ日・同じ本（本の指定なしを含む）が無いときだけ挿入する', () async {
      final helper = DatabaseHelper();
      await helper.insert(_bookRow('book-1'));
      Map<String, Object?> row(int date, String? bookId) => {
        'date': date,
        'book_id': bookId,
        'created_at': 0,
      };

      expect(
        await helper.insertReadingLogIfAbsent(row(mar1, 'book-1')),
        isNotNull,
      );
      expect(
        await helper.insertReadingLogIfAbsent(row(mar1, 'book-1')),
        isNull,
      );
      expect(await helper.insertReadingLogIfAbsent(row(mar1, null)), isNotNull);
      expect(await helper.insertReadingLogIfAbsent(row(mar1, null)), isNull);
      // 別の日なら同じ本でも記録できる
      expect(
        await helper.insertReadingLogIfAbsent(row(mar2, 'book-1')),
        isNotNull,
      );

      expect(await allLogs(helper), hasLength(3));
    });

    test('v11 から v12 へのマイグレーションで、重複した記録を最初の1件にまとめる', () async {
      final helper = DatabaseHelper();
      await helper.insert(_bookRow('book-1'));
      for (final (date, bookId) in [
        (mar1, 'book-1'),
        (mar1, 'book-1'),
        (mar1, null),
        (mar1, null),
        (mar2, 'book-1'),
      ]) {
        await helper.insertReadingLog({
          'date': date,
          'book_id': bookId,
          'created_at': 0,
        });
      }
      // v11 の DB として開き直す
      final db = await helper.database;
      await db.setVersion(11);
      await DatabaseHelper.resetForTest();

      final reopened = DatabaseHelper();
      expect(
        await (await reopened.database).getVersion(),
        DatabaseHelper.databaseVersion,
      );
      final logs = await allLogs(reopened);
      expect(logs.map((row) => (row['id'], row['date'], row['book_id'])), [
        (1, mar1, 'book-1'),
        (3, mar1, null),
        (5, mar2, 'book-1'),
      ]);
    });

    test('本を削除して「本の指定なし」が同じ日に重なったら、1件にまとめる', () async {
      final helper = DatabaseHelper();
      await helper.insert(_bookRow('book-1'));
      await helper.insertReadingLog({'date': mar1, 'created_at': 0});
      await helper.insertReadingLog({
        'date': mar1,
        'book_id': 'book-1',
        'created_at': 0,
      });

      await helper.delete('book-1');

      final logs = await allLogs(helper);
      expect(logs, hasLength(1));
      expect(logs.single['book_id'], isNull);
    });

    test('同じ日に読んだ2冊を続けて削除しても、ページ数は足し合わせて残る', () async {
      final helper = DatabaseHelper();
      for (final (id, pages) in [('book-1', 30), ('book-2', 12)]) {
        await helper.insert(_bookRow(id));
        await helper.insertReadingLog({
          'date': mar1,
          'book_id': id,
          'created_at': 0,
          'pages': pages,
        });
      }

      await helper.delete('book-1');
      await helper.delete('book-2');

      final log = (await allLogs(helper)).single;
      expect(log['book_id'], isNull);
      expect(log['pages'], 42);
    });

    test('バックアップから復元したとき、重複した記録を1件にまとめる', () async {
      final helper = DatabaseHelper();
      await helper.replaceAllTablesFromBackup({
        'books': [_bookRow('book-1')],
        'reading_logs': [
          {'id': 1, 'date': mar1, 'book_id': 'book-1', 'created_at': 0},
          {'id': 2, 'date': mar1, 'book_id': 'book-1', 'created_at': 0},
          {'id': 3, 'date': mar1, 'book_id': null, 'created_at': 0},
        ],
      });

      expect((await allLogs(helper)).map((row) => row['id']), [1, 3]);
    });
  });
}
