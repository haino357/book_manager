import 'package:book_manager/utils/app_logger.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

const _log = AppLogger('Database');

/// SQLiteデータベースヘルパー
class DatabaseHelper {
  factory DatabaseHelper() {
    _instance ??= DatabaseHelper._internal();
    return _instance!;
  }

  DatabaseHelper._internal();
  static const _databaseName = 'book_manager.db';
  static const _databaseVersion = 22;

  /// 現在のスキーマバージョン（バックアップに記録し、読み込めるかの判定にも使う）
  static const databaseVersion = _databaseVersion;

  static const tableName = 'books';
  static const readingHistoriesTable = 'reading_histories';
  static const bookMemosTable = 'book_memos';
  static const readingLogsTable = 'reading_logs';
  static const purchaseInfoTable = 'purchase_info';
  static const tagsTable = 'tags';
  static const bookTagsTable = 'book_tags';
  static const memoImagesTable = 'memo_images';
  static const readingSchedulesTable = 'reading_schedules';

  // シングルトンインスタンス
  static DatabaseHelper? _instance;
  static Database? _database;

  Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final databasesPath = await getDatabasesPath();
    final path = join(databasesPath, _databaseName);
    _log.info('データベースを開く（v$_databaseVersion）');

    return await openDatabase(
      path,
      version: _databaseVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    _log.info('データベースを新しく作る（v$version）');
    await db.execute('''
      CREATE TABLE $tableName (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        author TEXT,
        publisher TEXT,
        isbn TEXT,
        cover_url TEXT,
        cover_image TEXT,
        updated_at INTEGER,
        next_order INTEGER,
        memo TEXT,
        status INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        started_at INTEGER,
        completed_at INTEGER,
        rating INTEGER,
        price INTEGER,
        is_favorite INTEGER NOT NULL DEFAULT 0,
        total_pages INTEGER,
        current_page INTEGER,
        series_title TEXT,
        volume_number REAL
      )
    ''');
    await db.execute('''
      CREATE TABLE $readingHistoriesTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        book_id TEXT NOT NULL,
        started_at INTEGER,
        completed_at INTEGER,
        FOREIGN KEY (book_id) REFERENCES $tableName (id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE $bookMemosTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        book_id TEXT NOT NULL,
        type INTEGER NOT NULL DEFAULT 0,
        content TEXT NOT NULL,
        page INTEGER,
        section TEXT,
        is_completed INTEGER,
        comment TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY (book_id) REFERENCES $tableName (id) ON DELETE CASCADE
      )
    ''');
    await _createMemoImagesTable(db);
    await _createReadingLogsTable(db);
    await _createPurchaseInfoTable(db);
    await _createTagTables(db);
    await _createReadingSchedulesTable(db);
  }

  /// タグテーブルと、本とタグを結ぶ中間テーブルを作成（v10で追加）
  ///
  /// タグ名は大文字・小文字を区別せずに重複を許さない。
  /// 本またはタグを削除したら、中間テーブルの行も削除する。
  Future<void> _createTagTables(Database db) async {
    await db.execute('''
      CREATE TABLE $tagsTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE COLLATE NOCASE,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE $bookTagsTable (
        book_id TEXT NOT NULL,
        tag_id INTEGER NOT NULL,
        PRIMARY KEY (book_id, tag_id),
        FOREIGN KEY (book_id) REFERENCES $tableName (id) ON DELETE CASCADE,
        FOREIGN KEY (tag_id) REFERENCES $tagsTable (id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_${bookTagsTable}_tag_id ON $bookTagsTable (tag_id)',
    );
  }

  /// 購入情報テーブルを作成（v9で追加）
  ///
  /// 1冊に複数の購入情報を持てる。本を削除したら購入情報も削除する。
  Future<void> _createPurchaseInfoTable(Database db) async {
    await db.execute('''
      CREATE TABLE $purchaseInfoTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        book_id TEXT NOT NULL,
        format INTEGER NOT NULL,
        platform INTEGER,
        custom_platform TEXT,
        subscription INTEGER NOT NULL DEFAULT 0,
        purchased_at INTEGER,
        price INTEGER,
        note TEXT,
        FOREIGN KEY (book_id) REFERENCES $tableName (id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_${purchaseInfoTable}_book_id '
      'ON $purchaseInfoTable (book_id)',
    );
  }

  /// 読書記録テーブルを作成（v6で追加）
  ///
  /// 本を削除しても読書記録は残すため、book_id は ON DELETE SET NULL にする。
  Future<void> _createReadingLogsTable(Database db) async {
    await db.execute('''
      CREATE TABLE $readingLogsTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date INTEGER NOT NULL,
        book_id TEXT,
        created_at INTEGER NOT NULL,
        source INTEGER NOT NULL DEFAULT 0,
        pages INTEGER,
        FOREIGN KEY (book_id) REFERENCES $tableName (id) ON DELETE SET NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_${readingLogsTable}_date ON $readingLogsTable (date)',
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    _log.info('データベースを更新する（v$oldVersion → v$newVersion）');
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE $tableName ADD COLUMN started_at INTEGER');
      await db.execute('''
        CREATE TABLE $readingHistoriesTable (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          book_id TEXT NOT NULL,
          started_at INTEGER,
          completed_at INTEGER,
          FOREIGN KEY (book_id) REFERENCES $tableName (id) ON DELETE CASCADE
        )
      ''');
    }
    if (oldVersion < 3) {
      await db.execute('ALTER TABLE $tableName ADD COLUMN memo TEXT');
    }
    if (oldVersion < 4) {
      await db.execute('''
        CREATE TABLE $bookMemosTable (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          book_id TEXT NOT NULL,
          type INTEGER NOT NULL DEFAULT 0,
          content TEXT NOT NULL,
          page INTEGER,
          section TEXT,
          is_completed INTEGER,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          FOREIGN KEY (book_id) REFERENCES $tableName (id) ON DELETE CASCADE
        )
      ''');
      // 既存のbook.memoデータをbook_memosテーブルに移行（batch処理）
      final books = await db.query(
        tableName,
        columns: ['id', 'memo', 'created_at'],
        where: 'memo IS NOT NULL AND memo != ?',
        whereArgs: [''],
      );
      if (books.isNotEmpty) {
        final batch = db.batch();
        final now = DateTime.now().millisecondsSinceEpoch;
        for (final book in books) {
          batch.insert(bookMemosTable, {
            'book_id': book['id'],
            'type': 0, // note
            'content': book['memo'],
            'created_at': book['created_at'] ?? now,
            'updated_at': now,
          });
        }
        await batch.commit(noResult: true);
      }
    }
    if (oldVersion < 5) {
      await db.execute('ALTER TABLE $tableName ADD COLUMN rating INTEGER');
    }
    if (oldVersion < 6) {
      await _createReadingLogsTable(db);
    }
    if (oldVersion < 7) {
      await db.execute('ALTER TABLE $tableName ADD COLUMN price INTEGER');
      // v6 までの「未読」（status = 0）は購入済みの本を含んでいたため積読（3）に移す。
      // v7 から status = 0 は「未購入」の意味になる
      await db.update(
        tableName,
        {'status': 3},
        where: 'status = ?',
        whereArgs: [0],
      );
    }
    if (oldVersion < 8) {
      await db.execute(
        'ALTER TABLE $tableName ADD COLUMN is_favorite INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (oldVersion < 9) {
      await _createPurchaseInfoTable(db);
    }
    if (oldVersion < 10) {
      await _createTagTables(db);
    }
    if (oldVersion < 11) {
      // 読書ページ数の進捗（総ページ数・読んだページ）
      await db.execute('ALTER TABLE $tableName ADD COLUMN total_pages INTEGER');
      await db.execute(
        'ALTER TABLE $tableName ADD COLUMN current_page INTEGER',
      );
    }
    if (oldVersion < 12) {
      // 同じ日・同じ本の読書記録は1件だけにする（今までに重複して記録したものをまとめる）
      final hasReadingLogs = await db.rawQuery(
        "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?",
        [readingLogsTable],
      );
      if (hasReadingLogs.isNotEmpty) {
        await removeDuplicateReadingLogs(db);
      }
    }
    if (oldVersion < 13) {
      // シリーズ（巻数違いの本）をまとめるためのシリーズ名・巻数
      await _addColumnIfMissing(db, tableName, 'series_title', 'TEXT');
      await _addColumnIfMissing(db, tableName, 'volume_number', 'REAL');
    }
    if (oldVersion < 14) {
      // 読書記録の付け方（0 = 手で記録、1 = 本の更新から自動で記録）
      await _addColumnIfMissing(
        db,
        readingLogsTable,
        'source',
        'INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (oldVersion < 15) {
      // 引用のメモに付ける自分のコメント（引用文は今までどおり content に入れる）
      await _addColumnIfMissing(db, bookMemosTable, 'comment', 'TEXT');
    }
    if (oldVersion < 16) {
      // メモに付ける画像（ファイルはアプリのフォルダに置き、ここにはファイル名を持つ）
      await _createMemoImagesTable(db);
    }
    if (oldVersion < 17) {
      // 撮った・選んだ表紙の写真のファイル名（ファイルはアプリのフォルダに置く）
      await _addColumnIfMissing(db, tableName, 'cover_image', 'TEXT');
    }
    if (oldVersion < 18) {
      // 本の更新日時（本棚の「更新日」の並び替えに使う）
      await _addColumnIfMissing(db, tableName, 'updated_at', 'INTEGER');
      await fillMissingBookUpdatedAt(db);
    }
    if (oldVersion < 19) {
      // 「次に読む」の順番（1 から。リストに入っていなければ NULL）
      await _addColumnIfMissing(db, tableName, 'next_order', 'INTEGER');
    }
    if (oldVersion < 20) {
      // 出版社（今ある本は空のまま。詳細・編集画面で入れられる）
      await _addColumnIfMissing(db, tableName, 'publisher', 'TEXT');
    }
    if (oldVersion < 21) {
      // 読書の予定（決めた日時・曜日に知らせる）
      await _createReadingSchedulesTable(db);
    }
    if (oldVersion < 22) {
      // その日に読んだページ数（今までの記録は分からないので NULL のまま）
      await _addColumnIfMissing(db, readingLogsTable, 'pages', 'INTEGER');
    }
  }

  /// 更新日時が無い本に、その本でいちばん新しい日時を入れる
  ///
  /// 登録日・読書開始日・読了日・メモの更新日時・読書記録の日のうち、いちばん新しいもの。
  /// 登録日のままにすると、今ある本がすべて登録日順になってしまうため。
  /// マイグレーションと、更新日時の無い古いバックアップを復元したあとに使う。
  static Future<void> fillMissingBookUpdatedAt(DatabaseExecutor db) async {
    // とても古い DB には、メモ・読書記録のテーブルが無いことがある
    final tables = {
      for (final row in await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      ))
        row['name']! as String,
    };
    final candidates = [
      'created_at',
      'COALESCE(started_at, 0)',
      'COALESCE(completed_at, 0)',
      if (tables.contains(bookMemosTable))
        'COALESCE((SELECT MAX(updated_at) FROM $bookMemosTable '
            'WHERE book_id = $tableName.id), 0)',
      if (tables.contains(readingLogsTable))
        'COALESCE((SELECT MAX(date) FROM $readingLogsTable '
            'WHERE book_id = $tableName.id), 0)',
    ];
    await db.execute(
      'UPDATE $tableName SET updated_at = MAX(${candidates.join(', ')}) '
      'WHERE updated_at IS NULL',
    );
  }

  /// 本の更新日時を [at] にする（メモ・購入情報・タグ・読書記録を変えたとき）
  Future<void> touchBook(String bookId, DateTime at) async {
    final db = await database;
    await db.update(
      tableName,
      {'updated_at': at.millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [bookId],
    );
  }

  /// メモが付いている本の ID（メモが無ければ null）
  Future<String?> queryBookIdOfMemo(int memoId) async {
    final db = await database;
    final rows = await db.query(
      bookMemosTable,
      columns: ['book_id'],
      where: 'id = ?',
      whereArgs: [memoId],
    );
    return rows.isEmpty ? null : rows.first['book_id'] as String?;
  }

  /// 購入情報が付いている本の ID（購入情報が無ければ null）
  Future<String?> queryBookIdOfPurchaseInfo(int purchaseId) async {
    final db = await database;
    final rows = await db.query(
      purchaseInfoTable,
      columns: ['book_id'],
      where: 'id = ?',
      whereArgs: [purchaseId],
    );
    return rows.isEmpty ? null : rows.first['book_id'] as String?;
  }

  /// メモの画像のテーブル（メモを消すと一緒に消える）
  static Future<void> _createMemoImagesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $memoImagesTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        memo_id INTEGER NOT NULL,
        path TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (memo_id) REFERENCES $bookMemosTable (id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_memo_images_memo_id '
      'ON $memoImagesTable (memo_id)',
    );
  }

  /// 読書の予定のテーブル（v21で追加）
  ///
  /// くり返す予定は weekdays（例: '1,3,5'。1 = 月曜）、1回だけの予定は
  /// scheduled_date に値が入る。本を削除しても、予定は本の指定なしで残す。
  static Future<void> _createReadingSchedulesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $readingSchedulesTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        book_id TEXT,
        title TEXT NOT NULL,
        notify_hour INTEGER NOT NULL,
        notify_minute INTEGER NOT NULL,
        weekdays TEXT,
        scheduled_date INTEGER,
        duration_minutes INTEGER,
        is_enabled INTEGER NOT NULL DEFAULT 1,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (book_id) REFERENCES $tableName (id) ON DELETE SET NULL
      )
    ''');
  }

  /// 列が無いときだけ追加する（途中まで更新された DB でも失敗しないように）
  ///
  /// テーブル自体が無ければ何もしない（テーブルを作るときに列も作られる）。
  static Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String type,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    if (columns.isEmpty || columns.any((c) => c['name'] == column)) {
      return;
    }
    await db.execute('ALTER TABLE $table ADD COLUMN $column $type');
  }

  /// 本を挿入
  Future<int> insert(Map<String, dynamic> row) async {
    final db = await database;
    return await db.insert(tableName, row);
  }

  /// 全ての本を取得
  Future<List<Map<String, dynamic>>> queryAll() async {
    final db = await database;
    return await db.query(tableName, orderBy: 'created_at DESC');
  }

  /// IDで本を取得
  Future<Map<String, dynamic>?> queryById(String id) async {
    final db = await database;
    final results = await db.query(tableName, where: 'id = ?', whereArgs: [id]);
    return results.isNotEmpty ? results.first : null;
  }

  /// ステータスで本を取得
  Future<List<Map<String, dynamic>>> queryByStatus(int status) async {
    final db = await database;
    return await db.query(
      tableName,
      where: 'status = ?',
      whereArgs: [status],
      orderBy: 'created_at DESC',
    );
  }

  /// 本を更新
  ///
  /// 「次に読む」の順番（next_order）は変えない（[addToNextToRead] などで変える）。
  /// 古い本のデータで、並べ替えた順番を上書きしないため。
  Future<int> update(Map<String, dynamic> row) async {
    final db = await database;
    final id = row['id'];
    return await db.update(
      tableName,
      Map.of(row)..remove('next_order'),
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// 本を「次に読む」の最後に足す（もう入っていれば何もしない）
  Future<void> addToNextToRead(String bookId) async {
    final db = await database;
    await db.rawUpdate(
      'UPDATE $tableName SET next_order = '
      '(SELECT COALESCE(MAX(next_order), 0) + 1 FROM $tableName) '
      'WHERE id = ? AND next_order IS NULL',
      [bookId],
    );
  }

  /// 本を「次に読む」から外し、残りの順番を詰める
  Future<void> removeFromNextToRead(String bookId) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
        tableName,
        {'next_order': null},
        where: 'id = ?',
        whereArgs: [bookId],
      );
      await renumberNextToRead(txn);
    });
  }

  /// 「次に読む」を [bookIds] の順に並べ替える
  ///
  /// [bookIds] に無い、リストに入っている本は、今の順のまま後ろに付ける。
  Future<void> reorderNextToRead(List<String> bookIds) async {
    final db = await database;
    await db.transaction((txn) async {
      final listed = await _nextToReadIds(txn);
      final ordered = [
        ...bookIds.where(listed.contains),
        ...listed.where((id) => !bookIds.contains(id)),
      ];
      await _writeNextOrder(txn, ordered);
    });
  }

  /// 「次に読む」の順番を 1 から詰め直す（外した・削除した本の分の穴をなくす）
  static Future<void> renumberNextToRead(DatabaseExecutor db) async {
    await _writeNextOrder(db, await _nextToReadIds(db));
  }

  static Future<List<String>> _nextToReadIds(DatabaseExecutor db) async {
    final rows = await db.query(
      tableName,
      columns: ['id'],
      where: 'next_order IS NOT NULL',
      orderBy: 'next_order ASC, created_at ASC',
    );
    return [for (final row in rows) row['id']! as String];
  }

  static Future<void> _writeNextOrder(
    DatabaseExecutor db,
    List<String> orderedIds,
  ) async {
    final batch = db.batch();
    for (final (index, id) in orderedIds.indexed) {
      batch.update(
        tableName,
        {'next_order': index + 1},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 本を削除
  ///
  /// 読書記録の本は「本の指定なし」になるため、同じ日に「本の指定なし」の記録が
  /// 重なったら1件にまとめる（読んだページ数は足し合わせる）。
  Future<int> delete(String id) async {
    final db = await database;
    return await db.transaction((txn) async {
      final count = await txn.delete(
        tableName,
        where: 'id = ?',
        whereArgs: [id],
      );
      await mergeDuplicateReadingLogs(txn);
      await renumberNextToRead(txn);
      return count;
    });
  }

  /// 読書履歴を挿入
  Future<int> insertHistory(Map<String, dynamic> row) async {
    final db = await database;
    return await db.insert(readingHistoriesTable, row);
  }

  /// 本IDで読書履歴を取得
  Future<List<Map<String, dynamic>>> queryHistoriesByBookId(
    String bookId,
  ) async {
    final db = await database;
    return await db.query(
      readingHistoriesTable,
      where: 'book_id = ?',
      whereArgs: [bookId],
      orderBy: 'id ASC',
    );
  }

  /// 全ての読書履歴を取得
  Future<List<Map<String, dynamic>>> queryAllHistories() async {
    final db = await database;
    return await db.query(readingHistoriesTable, orderBy: 'id ASC');
  }

  /// 本IDで読書履歴を削除
  Future<int> deleteHistoriesByBookId(String bookId) async {
    final db = await database;
    return await db.delete(
      readingHistoriesTable,
      where: 'book_id = ?',
      whereArgs: [bookId],
    );
  }

  /// メモを挿入
  Future<int> insertMemo(Map<String, dynamic> row) async {
    final db = await database;
    return await db.insert(bookMemosTable, row);
  }

  /// 本IDでメモを取得
  Future<List<Map<String, dynamic>>> queryMemosByBookId(String bookId) async {
    final db = await database;
    return await db.query(
      bookMemosTable,
      where: 'book_id = ?',
      whereArgs: [bookId],
      orderBy: 'created_at DESC',
    );
  }

  /// メモを更新
  Future<int> updateMemo(Map<String, dynamic> row) async {
    final db = await database;
    final id = row['id'];
    return await db.update(
      bookMemosTable,
      row,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// メモを削除
  Future<int> deleteMemo(int id) async {
    final db = await database;
    return await db.delete(bookMemosTable, where: 'id = ?', whereArgs: [id]);
  }

  /// 本のメモに付いた画像を、メモの ID ごとに並び順どおりに取得
  Future<List<Map<String, dynamic>>> queryMemoImagesByBookId(
    String bookId,
  ) async {
    final db = await database;
    return await db.rawQuery(
      'SELECT i.* FROM $memoImagesTable i '
      'JOIN $bookMemosTable m ON m.id = i.memo_id '
      'WHERE m.book_id = ? ORDER BY i.memo_id, i.sort_order',
      [bookId],
    );
  }

  /// メモの画像を [fileNames] の並びに置き換える
  Future<void> replaceMemoImages(
    int memoId,
    List<String> fileNames, {
    required int createdAt,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        memoImagesTable,
        where: 'memo_id = ?',
        whereArgs: [memoId],
      );
      for (final (index, fileName) in fileNames.indexed) {
        await txn.insert(memoImagesTable, {
          'memo_id': memoId,
          'path': fileName,
          'sort_order': index,
          'created_at': createdAt,
        });
      }
    });
  }

  /// 使っている全てのメモの画像のファイル名（使わなくなったファイルを消すため）
  Future<Set<String>> queryAllMemoImageFileNames() async {
    final db = await database;
    final rows = await db.query(memoImagesTable, columns: ['path']);
    return {for (final row in rows) row['path']! as String};
  }

  /// 本に付けている表紙の写真のファイル名（全部）
  Future<Set<String>> queryAllCoverImageFileNames() async {
    final db = await database;
    final rows = await db.query(
      tableName,
      columns: ['cover_image'],
      where: 'cover_image IS NOT NULL',
    );
    return {for (final row in rows) row['cover_image']! as String};
  }

  /// 本IDでメモを全削除
  Future<int> deleteMemosByBookId(String bookId) async {
    final db = await database;
    return await db.delete(
      bookMemosTable,
      where: 'book_id = ?',
      whereArgs: [bookId],
    );
  }

  /// 読書記録を挿入
  Future<int> insertReadingLog(Map<String, dynamic> row) async {
    final db = await database;
    return await db.insert(readingLogsTable, row);
  }

  /// 同じ日・同じ本（本の指定なしを含む）の記録が無ければ挿入する
  ///
  /// 挿入したら ID、すでにあれば null を返す。確認と挿入は1つのトランザクションで行う。
  Future<int?> insertReadingLogIfAbsent(Map<String, Object?> row) async {
    final db = await database;
    return await db.transaction((txn) async {
      // IS は NULL 同士も同じとみなす（本の指定なしの重複も防ぐ）
      final existing = await txn.query(
        readingLogsTable,
        columns: ['id'],
        where: 'date = ? AND book_id IS ?',
        whereArgs: [row['date'], row['book_id']],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        return null;
      }
      return await txn.insert(readingLogsTable, row);
    });
  }

  /// 本の自動の読書記録のうち、[dates]（日付のミリ秒）の日のものを消す
  ///
  /// 手で付けた記録（source = 0）は消さない。消した件数を返す。
  /// [keepWithPages] なら、読んだページ数が入っている記録も消さない。
  Future<int> deleteAutoReadingLogs(
    String bookId,
    List<int> dates, {
    bool keepWithPages = false,
  }) async {
    if (dates.isEmpty) {
      return 0;
    }
    final db = await database;
    return await db.delete(
      readingLogsTable,
      where:
          'source = 1 AND book_id = ? AND date IN '
          '(${List.filled(dates.length, '?').join(', ')})'
          '${keepWithPages ? ' AND IFNULL(pages, 0) = 0' : ''}',
      whereArgs: [bookId, ...dates],
    );
  }

  /// 本の [date]（日付のミリ秒）の自動の読書記録に入っているページ数（無ければ 0）
  Future<int> queryAutoReadingLogPages(String bookId, int date) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT IFNULL(SUM(pages), 0) AS pages FROM $readingLogsTable '
      'WHERE source = 1 AND book_id = ? AND date = ?',
      [bookId, date],
    );
    return rows.single['pages']! as int;
  }

  /// 本の [date]（日付のミリ秒）の読書記録のページ数に [pages] を足す
  ///
  /// [pages] が負なら引く（0 より小さくしない。ページ数の無い記録はそのまま）。
  /// 記録が無ければ何もしない。
  Future<void> addReadingLogPages(String bookId, int date, int pages) async {
    final db = await database;
    await db.rawUpdate(
      'UPDATE $readingLogsTable SET pages = MAX(0, IFNULL(pages, 0) + ?) '
      'WHERE book_id = ? AND date = ?'
      '${pages < 0 ? ' AND pages IS NOT NULL' : ''}',
      [pages, bookId, date],
    );
  }

  /// 同じ日・同じ本（本の指定なしを含む）の読書記録が複数あれば、1件にまとめる
  ///
  /// 読んだページ数は足し合わせて、残す記録（最初の1件）に入れる。
  static Future<void> mergeDuplicateReadingLogs(DatabaseExecutor db) async {
    await db.execute('''
      UPDATE $readingLogsTable
      SET pages = (
        SELECT SUM(same.pages) FROM $readingLogsTable AS same
        WHERE same.date = $readingLogsTable.date
          AND same.book_id IS $readingLogsTable.book_id
      )
      WHERE id IN (
        SELECT MIN(id) FROM $readingLogsTable
        GROUP BY date, IFNULL(book_id, '')
        HAVING COUNT(*) > 1
      )
    ''');
    await removeDuplicateReadingLogs(db);
  }

  /// 同じ日・同じ本（本の指定なしを含む）の読書記録が複数あれば、最初の1件だけを残す
  ///
  /// ページ数の列が無い v12 へのマイグレーションでも使う。
  static Future<void> removeDuplicateReadingLogs(DatabaseExecutor db) async {
    await db.execute('''
      DELETE FROM $readingLogsTable
      WHERE id NOT IN (
        SELECT MIN(id) FROM $readingLogsTable
        GROUP BY date, IFNULL(book_id, '')
      )
    ''');
  }

  /// 日付範囲で読書記録を取得（start 以上 end 未満、ミリ秒）
  Future<List<Map<String, dynamic>>> queryReadingLogsByDateRange(
    int start,
    int end,
  ) async {
    final db = await database;
    return await db.query(
      readingLogsTable,
      where: 'date >= ? AND date < ?',
      whereArgs: [start, end],
      orderBy: 'date ASC, created_at ASC',
    );
  }

  /// 読書した日付の一覧を新しい順に重複なしで取得（ミリ秒）
  Future<List<int>> queryDistinctReadingLogDates() async {
    final db = await database;
    final rows = await db.query(
      readingLogsTable,
      columns: ['date'],
      distinct: true,
      orderBy: 'date DESC',
    );
    return rows.map((row) => row['date']! as int).toList();
  }

  /// 読書記録を削除
  Future<int> deleteReadingLog(int id) async {
    final db = await database;
    return await db.delete(readingLogsTable, where: 'id = ?', whereArgs: [id]);
  }

  /// 全ての読書の予定を、時刻の早い順に取得
  Future<List<Map<String, dynamic>>> queryAllReadingSchedules() async {
    final db = await database;
    return await db.query(
      readingSchedulesTable,
      orderBy: 'notify_hour ASC, notify_minute ASC, id ASC',
    );
  }

  /// 読書の予定を挿入
  Future<int> insertReadingSchedule(Map<String, dynamic> row) async {
    final db = await database;
    return await db.insert(readingSchedulesTable, row);
  }

  /// 読書の予定を更新（[row] にある列だけ）
  Future<int> updateReadingSchedule(int id, Map<String, dynamic> row) async {
    final db = await database;
    return await db.update(
      readingSchedulesTable,
      row,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// 読書の予定を削除
  Future<int> deleteReadingSchedule(int id) async {
    final db = await database;
    return await db.delete(
      readingSchedulesTable,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// 購入情報を挿入
  Future<int> insertPurchaseInfo(Map<String, dynamic> row) async {
    final db = await database;
    return await db.insert(purchaseInfoTable, row);
  }

  /// 本IDで購入情報を取得（購入日の古い順。購入日なしは最後）
  /// 全ての購入情報（積読の金額・期間の計算に使う）
  Future<List<Map<String, dynamic>>> queryAllPurchaseInfos() async {
    final db = await database;
    return await db.query(
      purchaseInfoTable,
      orderBy: 'purchased_at IS NULL, purchased_at ASC, id ASC',
    );
  }

  Future<List<Map<String, dynamic>>> queryPurchaseInfosByBookId(
    String bookId,
  ) async {
    final db = await database;
    return await db.query(
      purchaseInfoTable,
      where: 'book_id = ?',
      whereArgs: [bookId],
      orderBy: 'purchased_at IS NULL, purchased_at ASC, id ASC',
    );
  }

  /// 購入情報を更新
  Future<int> updatePurchaseInfo(Map<String, dynamic> row) async {
    final db = await database;
    return await db.update(
      purchaseInfoTable,
      row,
      where: 'id = ?',
      whereArgs: [row['id']],
    );
  }

  /// 購入情報を削除
  Future<int> deletePurchaseInfo(int id) async {
    final db = await database;
    return await db.delete(purchaseInfoTable, where: 'id = ?', whereArgs: [id]);
  }

  /// タグを挿入
  Future<int> insertTag(Map<String, dynamic> row) async {
    final db = await database;
    return await db.insert(tagsTable, row);
  }

  /// 全てのタグを名前順で取得（各タグが付いた本の冊数 `book_count` 付き）
  Future<List<Map<String, dynamic>>> queryAllTagsWithBookCount() async {
    final db = await database;
    return await db.rawQuery('''
      SELECT t.id, t.name, t.created_at, COUNT(bt.book_id) AS book_count
      FROM $tagsTable t
      LEFT JOIN $bookTagsTable bt ON bt.tag_id = t.id
      GROUP BY t.id
      ORDER BY t.name COLLATE NOCASE ASC, t.id ASC
    ''');
  }

  /// 名前でタグを取得（大文字・小文字を区別しない）
  Future<Map<String, dynamic>?> queryTagByName(String name) async {
    final db = await database;
    final results = await db.query(
      tagsTable,
      where: 'name = ? COLLATE NOCASE',
      whereArgs: [name],
    );
    return results.isNotEmpty ? results.first : null;
  }

  /// タグを更新
  Future<int> updateTag(Map<String, dynamic> row) async {
    final db = await database;
    return await db.update(
      tagsTable,
      row,
      where: 'id = ?',
      whereArgs: [row['id']],
    );
  }

  /// タグを削除（本との紐付けも削除される）
  Future<int> deleteTag(int id) async {
    final db = await database;
    return await db.delete(tagsTable, where: 'id = ?', whereArgs: [id]);
  }

  /// 本IDでタグを名前順で取得
  Future<List<Map<String, dynamic>>> queryTagsByBookId(String bookId) async {
    final db = await database;
    return await db.rawQuery(
      '''
      SELECT t.id, t.name, t.created_at
      FROM $tagsTable t
      INNER JOIN $bookTagsTable bt ON bt.tag_id = t.id
      WHERE bt.book_id = ?
      ORDER BY t.name COLLATE NOCASE ASC, t.id ASC
    ''',
      [bookId],
    );
  }

  /// 本とタグの紐付けを全て取得
  Future<List<Map<String, dynamic>>> queryAllBookTags() async {
    final db = await database;
    return await db.query(bookTagsTable);
  }

  /// 本に付けるタグを置き換える（1つのトランザクションで実行）
  Future<void> replaceBookTags(String bookId, Iterable<int> tagIds) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        bookTagsTable,
        where: 'book_id = ?',
        whereArgs: [bookId],
      );
      final batch = txn.batch();
      for (final tagId in tagIds.toSet()) {
        batch.insert(bookTagsTable, {'book_id': bookId, 'tag_id': tagId});
      }
      await batch.commit(noResult: true);
    });
  }

  /// 複数の本に、タグをまとめて付ける・外す（1つのトランザクションで実行）
  ///
  /// [addTagIds] は [bookIds] の全ての本に付け（すでに付いていればそのまま）、
  /// [removeTagIds] は全ての本から外す。ほかのタグには触れない。
  Future<void> updateTagsOfBooks({
    required Iterable<String> bookIds,
    Iterable<int> addTagIds = const [],
    Iterable<int> removeTagIds = const [],
  }) async {
    final books = bookIds.toSet().toList();
    final removing = removeTagIds.toSet().toList();
    if (books.isEmpty) {
      return;
    }
    final db = await database;
    await db.transaction((txn) async {
      if (removing.isNotEmpty) {
        await txn.delete(
          bookTagsTable,
          where:
              'book_id IN (${_placeholders(books.length)}) '
              'AND tag_id IN (${_placeholders(removing.length)})',
          whereArgs: [...books, ...removing],
        );
      }
      final batch = txn.batch();
      for (final tagId in addTagIds.toSet()) {
        for (final bookId in books) {
          batch.insert(bookTagsTable, {
            'book_id': bookId,
            'tag_id': tagId,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
      }
      await batch.commit(noResult: true);
    });
  }

  static String _placeholders(int count) => List.filled(count, '?').join(',');

  /// バックアップの対象にするテーブル（親のテーブルを先に並べる）
  ///
  /// 復元するときはこの順に挿入し、逆の順に削除する。
  static const backupTables = [
    tableName,
    tagsTable,
    readingHistoriesTable,
    bookMemosTable,
    memoImagesTable,
    readingLogsTable,
    purchaseInfoTable,
    bookTagsTable,
    readingSchedulesTable,
  ];

  /// バックアップ用に、全てのテーブルの全ての行を取得する
  Future<Map<String, List<Map<String, Object?>>>>
  queryAllTablesForBackup() async {
    final db = await database;
    return {for (final table in backupTables) table: await db.query(table)};
  }

  /// 全てのテーブルの中身を [tables] で置き換える（バックアップからの復元）
  ///
  /// 1つのトランザクションで実行するため、途中で失敗したら元のデータのまま残る。
  /// 今のスキーマにない列は無視し、行にない列はテーブルの初期値になる。
  /// [tables] にないテーブルは空になる。
  Future<void> replaceAllTablesFromBackup(
    Map<String, List<Map<String, Object?>>> tables,
  ) async {
    final db = await database;
    _log.info(
      'バックアップから復元する（'
      '${[for (final table in backupTables) '$table: ${tables[table]?.length ?? 0}'].join('、')}）',
    );
    await db.transaction((txn) async {
      for (final table in backupTables.reversed) {
        await txn.delete(table);
      }
      for (final table in backupTables) {
        final rows = tables[table];
        if (rows == null || rows.isEmpty) {
          continue;
        }
        final columns = (await txn.rawQuery('PRAGMA table_info($table)'))
            .map((column) => column['name']! as String)
            .toSet();
        final batch = txn.batch();
        for (final row in rows) {
          batch.insert(table, {
            for (final entry in row.entries)
              if (columns.contains(entry.key)) entry.key: entry.value,
          });
        }
        await batch.commit(noResult: true);
      }
      // 古いバックアップには、同じ日・同じ本の記録が重なっていることがある
      await mergeDuplicateReadingLogs(txn);
      // 更新日時の無い古いバックアップは、マイグレーションと同じ方法で入れる
      await fillMissingBookUpdatedAt(txn);
    });
  }

  /// テスト用: 開いているデータベースを閉じ、次回アクセス時に開き直させる
  @visibleForTesting
  static Future<void> resetForTest() async {
    await _database?.close();
    _database = null;
  }
}
