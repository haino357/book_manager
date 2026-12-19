import 'dart:io';

import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/backup_data.dart';
import 'package:book_manager/services/backup_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// 7種類のテーブル全てにデータを入れる
Future<void> _insertSampleData(DatabaseHelper helper) async {
  await helper.insert({
    'id': 'b1',
    'title': 'こころ',
    'author': '夏目漱石',
    'isbn': '9784003101018',
    'status': 2,
    'created_at': 1,
    'completed_at': 2,
    'rating': 5,
    'price': 990,
    'is_favorite': 1,
  });
  await helper.insert({
    'id': 'b2',
    'title': '三四郎',
    'status': 3,
    'created_at': 3,
  });
  await helper.insertHistory({
    'book_id': 'b1',
    'started_at': 10,
    'completed_at': 20,
  });
  await helper.insertMemo({
    'book_id': 'b1',
    'type': 1,
    'content': '私は淋しい人間です\n改行を含むメモ, カンマも',
    'page': 120,
    'section': '下 先生と遺書',
    'comment': '引用に付けたコメント',
    'created_at': 30,
    'updated_at': 31,
  });
  await helper.insertReadingLog({
    'date': 40,
    'book_id': 'b1',
    'created_at': 41,
  });
  await helper.insertReadingLog({'date': 50, 'created_at': 51});
  await helper.insertPurchaseInfo({
    'book_id': 'b1',
    'format': 1,
    'platform': 10,
    'subscription': 1,
    'purchased_at': 60,
    'price': 0,
    'note': 'Kindle+',
  });
  final novel = await helper.insertTag({'name': '小説', 'created_at': 70});
  final reread = await helper.insertTag({'name': '再読したい', 'created_at': 71});
  await helper.replaceBookTags('b1', [novel, reread]);
  await helper.replaceBookTags('b2', [novel]);
}

void main() {
  late String dbPath;
  late Directory tempDir;
  late DatabaseHelper helper;
  late BackupService service;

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
    helper = DatabaseHelper();
    service = BackupService();
  });

  tearDown(() async {
    await DatabaseHelper.resetForTest();
    await deleteDatabase(dbPath);
  });

  /// DB を消して、新しい端末と同じ空の状態にする
  Future<void> startFreshDevice() async {
    await DatabaseHelper.resetForTest();
    await deleteDatabase(dbPath);
  }

  test('書き出したファイルを新しい端末で復元すると、全てのデータが元どおりになる', () async {
    await _insertSampleData(helper);
    final before = await helper.queryAllTablesForBackup();
    final json = (await service.createBackup(
      appVersion: '1.0.0',
      now: DateTime(2026, 12, 18),
    )).toJson();

    await startFreshDevice();
    expect(await helper.queryAll(), isEmpty);
    await service.restore(service.parse(json));

    final after = await helper.queryAllTablesForBackup();
    expect(after, before);
    expect(after['book_memos']!.single['comment'], '引用に付けたコメント');
    expect(after.keys, DatabaseHelper.backupTables);
    for (final table in DatabaseHelper.backupTables) {
      expect(after[table], isNotEmpty, reason: table);
    }
  });

  test('バックアップには DB のバージョンとアプリのバージョンを記録する', () async {
    final backup = await service.createBackup(
      appVersion: '1.2.3',
      now: DateTime(2026, 12, 18),
    );

    expect(backup.databaseVersion, DatabaseHelper.databaseVersion);
    expect(backup.appVersion, '1.2.3');
    expect(backup.formatVersion, BackupData.currentFormatVersion);
  });

  test('復元すると今のデータは消え、バックアップの内容だけになる', () async {
    await _insertSampleData(helper);
    final json = (await service.createBackup(appVersion: '1.0.0')).toJson();
    await helper.insert({
      'id': 'b3',
      'title': '門',
      'status': 3,
      'created_at': 9,
    });
    await helper.insertTag({'name': '後で消える', 'created_at': 9});

    await service.restore(service.parse(json));

    expect(
      (await helper.queryAll()).map((b) => b['id']),
      unorderedEquals(['b1', 'b2']),
    );
    expect(await helper.queryTagByName('後で消える'), isNull);
  });

  test('復元後に追加したメモ・タグの ID が、復元したものと重ならない', () async {
    await _insertSampleData(helper);
    final json = (await service.createBackup(appVersion: '1.0.0')).toJson();
    await startFreshDevice();
    await service.restore(service.parse(json));

    final memoId = await helper.insertMemo({
      'book_id': 'b2',
      'content': '新しいメモ',
      'created_at': 0,
      'updated_at': 0,
    });
    final tagId = await helper.insertTag({'name': '新しいタグ', 'created_at': 0});

    expect(memoId, greaterThan(1));
    expect(tagId, greaterThan(2));
  });

  test('途中で失敗したら、今のデータのまま残る', () async {
    await _insertSampleData(helper);
    final before = await helper.queryAllTablesForBackup();
    // 存在しない本のメモ（外部キー違反）を含むバックアップ
    final broken = BackupData(
      formatVersion: 1,
      databaseVersion: DatabaseHelper.databaseVersion,
      appVersion: '1.0.0',
      exportedAt: DateTime(2026),
      tables: {
        'books': [
          {'id': 'x', 'title': '別の本', 'status': 0, 'created_at': 0},
        ],
        'book_memos': [
          {
            'book_id': 'missing',
            'content': 'x',
            'created_at': 0,
            'updated_at': 0,
          },
        ],
      },
    );

    await expectLater(service.restore(broken), throwsA(anything));

    expect(await helper.queryAllTablesForBackup(), before);
  });

  test('古いバージョンのバックアップ（列やテーブルが足りない）も復元でき、初期値が入る', () async {
    final old = BackupData(
      formatVersion: 1,
      databaseVersion: 7,
      appVersion: '0.9.0',
      exportedAt: DateTime(2026),
      tables: {
        // is_favorite（v8）がない。購入情報・タグ（v9・v10）のテーブルもない
        'books': [
          {'id': 'b1', 'title': 'こころ', 'status': 2, 'created_at': 0},
        ],
        // 今のスキーマにない列は無視する
        'reading_logs': [
          {
            'id': 1,
            'date': 5,
            'book_id': 'b1',
            'created_at': 6,
            'unknown': 'x',
          },
        ],
      },
    );

    await service.restore(old);

    final book = await helper.queryById('b1');
    expect(book?['is_favorite'], 0);
    expect(await helper.queryReadingLogsByDateRange(0, 10), hasLength(1));
    expect(await helper.queryAllTagsWithBookCount(), isEmpty);
  });

  test('comment の列が無いバックアップ（v15 より前）の引用も、そのまま復元できる', () async {
    final old = BackupData(
      formatVersion: 1,
      databaseVersion: 14,
      appVersion: '1.0.0',
      exportedAt: DateTime(2026),
      tables: {
        'books': [
          {'id': 'b1', 'title': 'こころ', 'status': 2, 'created_at': 0},
        ],
        'book_memos': [
          {
            'id': 1,
            'book_id': 'b1',
            'type': 1,
            'content': '向上心のないものは馬鹿だ',
            'page': 123,
            'created_at': 0,
            'updated_at': 0,
          },
        ],
      },
    );

    await service.restore(old);

    final memo = (await helper.queryMemosByBookId('b1')).single;
    expect(memo['content'], '向上心のないものは馬鹿だ');
    expect(memo['comment'], isNull);
  });

  test('ファイル名に書き出した日時を入れる', () {
    expect(
      BackupService.fileName(DateTime(2026, 1, 2, 3, 4)),
      'tsundoku-backup-20260102-0304.json',
    );
  });
}
