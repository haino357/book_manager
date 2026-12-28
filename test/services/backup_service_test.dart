import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/backup_data.dart';
import 'package:book_manager/services/backup_service.dart';
import 'package:book_manager/services/image_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// 8種類のテーブル全てにデータを入れる（メモの画像・表紙の写真のファイルも置く）
Future<void> _insertSampleData(
  DatabaseHelper helper,
  MemoImageStorage storage,
  CoverImageStorage covers,
) async {
  await helper.insert({
    'id': 'b1',
    'title': 'こころ',
    'author': '夏目漱石',
    'publisher': '岩波書店',
    'isbn': '9784003101018',
    'status': 2,
    'created_at': 1,
    'completed_at': 2,
    'rating': 5,
    'price': 990,
    'is_favorite': 1,
    'cover_image': 'cover.jpg',
    'updated_at': 50,
  });
  await covers.writeAll({
    'cover.jpg': Uint8List.fromList([7, 8, 9]),
  });
  await helper.insert({
    'id': 'b2',
    'title': '三四郎',
    'status': 3,
    'created_at': 3,
    'updated_at': 3,
    'next_order': 1,
  });
  await helper.insertHistory({
    'book_id': 'b1',
    'started_at': 10,
    'completed_at': 20,
  });
  final memoId = await helper.insertMemo({
    'book_id': 'b1',
    'type': 1,
    'content': '私は淋しい人間です\n改行を含むメモ, カンマも',
    'page': 120,
    'section': '下 先生と遺書',
    'comment': '引用に付けたコメント',
    'created_at': 30,
    'updated_at': 31,
  });
  await storage.writeAll({
    'page.jpg': Uint8List.fromList([1, 2, 3]),
    'note.jpg': Uint8List.fromList([4, 5]),
  });
  await helper.replaceMemoImages(memoId, [
    'page.jpg',
    'note.jpg',
  ], createdAt: 32);
  await helper.insertReadingLog({
    'date': 40,
    'book_id': 'b1',
    'created_at': 41,
    'source': 1,
    'pages': 35,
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
  await helper.insertReadingSchedule({
    'book_id': 'b1',
    'title': '朝の読書',
    'notify_hour': 7,
    'notify_minute': 0,
    'weekdays': '1,3,5',
    'created_at': 1,
  });
}

void main() {
  late String dbPath;
  late Directory tempDir;
  late DatabaseHelper helper;
  late BackupService service;
  late MemoImageStorage storage;
  late CoverImageStorage covers;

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
    final imageBase = await tempDir.createTemp('images');
    storage = MemoImageStorage(baseDirectory: () async => imageBase);
    covers = CoverImageStorage(baseDirectory: () async => imageBase);
    service = BackupService(imageStorage: storage, coverStorage: covers);
  });

  tearDown(() async {
    await DatabaseHelper.resetForTest();
    await deleteDatabase(dbPath);
  });

  /// DB と画像を消して、新しい端末と同じ空の状態にする
  Future<void> startFreshDevice() async {
    await DatabaseHelper.resetForTest();
    await deleteDatabase(dbPath);
    await storage.removeUnused({});
    await covers.removeUnused({});
  }

  /// 表紙の写真のフォルダにあるファイルの名前と中身
  Future<Map<String, List<int>>> coverFiles() async {
    final dir = await covers.directory();
    return {
      for (final file in dir.listSync().whereType<File>())
        file.uri.pathSegments.last: file.readAsBytesSync(),
    };
  }

  /// 画像のフォルダにあるファイルの名前と中身
  Future<Map<String, List<int>>> imageFiles() async {
    final dir = await storage.directory();
    return {
      for (final file in dir.listSync().whereType<File>())
        file.uri.pathSegments.last: file.readAsBytesSync(),
    };
  }

  test('書き出したファイルを新しい端末で復元すると、全てのデータと画像が元どおりになる', () async {
    await _insertSampleData(helper, storage, covers);
    final before = await helper.queryAllTablesForBackup();
    final file = BackupService.encode(
      await service.createBackup(
        appVersion: '1.0.0',
        now: DateTime(2026, 12, 18),
      ),
    );

    await startFreshDevice();
    expect(await helper.queryAll(), isEmpty);
    expect(await imageFiles(), isEmpty);
    await service.restore(service.decode(file));

    expect(await imageFiles(), {
      'page.jpg': [1, 2, 3],
      'note.jpg': [4, 5],
    });
    expect(await coverFiles(), {
      'cover.jpg': [7, 8, 9],
    });
    final after = await helper.queryAllTablesForBackup();
    expect(after, before);
    expect(after['book_memos']!.single['comment'], '引用に付けたコメント');
    expect(after['books']!.firstWhere((b) => b['id'] == 'b2')['next_order'], 1);
    expect(
      {for (final book in after['books']!) book['id']: book['publisher']},
      {'b1': '岩波書店', 'b2': null},
    );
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
    await _insertSampleData(helper, storage, covers);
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
    await _insertSampleData(helper, storage, covers);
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

  test('途中で失敗したら、今のデータと画像のまま残る', () async {
    await _insertSampleData(helper, storage, covers);
    final before = await helper.queryAllTablesForBackup();
    final imagesBefore = await imageFiles();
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
    expect(await imageFiles(), imagesBefore);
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
    expect(book?['publisher'], isNull);
    final log = (await helper.queryReadingLogsByDateRange(0, 10)).single;
    expect(log['pages'], isNull);
    expect(await helper.queryAllTagsWithBookCount(), isEmpty);
  });

  test('更新日時の無いバックアップ（v18 より前）は、本でいちばん新しい日時を更新日時にする', () async {
    final old = BackupData(
      formatVersion: 1,
      databaseVersion: 17,
      appVersion: '1.0.0',
      exportedAt: DateTime(2026),
      tables: {
        'books': [
          {'id': 'old', 'title': 'こころ', 'status': 2, 'created_at': 10},
          {
            'id': 'kept',
            'title': '三四郎',
            'status': 2,
            'created_at': 10,
            'updated_at': 99,
          },
        ],
        'book_memos': [
          {
            'id': 1,
            'book_id': 'old',
            'content': 'メモ',
            'created_at': 20,
            'updated_at': 40,
          },
        ],
      },
    );

    await service.restore(old);

    // 更新日時の無い本はメモの更新日時で埋め、ある本はバックアップの値のまま
    expect((await helper.queryById('old'))!['updated_at'], 40);
    expect((await helper.queryById('kept'))!['updated_at'], 99);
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
      'tsundoku-backup-20260102-0304.zip',
    );
  });

  group('ファイルの形', () {
    BackupData backupOf({Map<String, Uint8List> images = const {}}) =>
        BackupData(
          formatVersion: 1,
          databaseVersion: DatabaseHelper.databaseVersion,
          appVersion: '1.0.0',
          exportedAt: DateTime.utc(2026, 12, 20),
          tables: const {
            'books': [
              {'id': 'b1', 'title': 'こころ', 'status': 2, 'created_at': 0},
            ],
          },
          images: images,
        );

    test('ZIP に backup.json と memo_images/ の画像を入れる', () {
      final bytes = BackupService.encode(
        backupOf(
          images: {
            'a.jpg': Uint8List.fromList([9]),
          },
        ),
      );
      final archive = ZipDecoder().decodeBytes(bytes);

      expect(archive.files.map((f) => f.name), [
        'backup.json',
        'memo_images/a.jpg',
      ]);
      final json = utf8.decode(archive.findFile('backup.json')!.content);
      expect(jsonDecode(json), containsPair('format', 'tsundoku-backup'));
    });

    test('表紙の写真は cover_images/ に入れ、読み込むと分けて取り出す', () {
      final bytes = BackupService.encode(
        backupOf(
          images: {
            'm.jpg': Uint8List.fromList([1]),
          },
        ).withImages(
          {
            'm.jpg': Uint8List.fromList([1]),
          },
          covers: {
            'c.jpg': Uint8List.fromList([2]),
          },
        ),
      );

      expect(ZipDecoder().decodeBytes(bytes).files.map((f) => f.name), [
        'backup.json',
        'memo_images/m.jpg',
        'cover_images/c.jpg',
      ]);
      final backup = service.decode(bytes);
      expect(backup.images.keys, ['m.jpg']);
      expect(backup.covers.keys, ['c.jpg']);
      expect(backup.covers['c.jpg'], [2]);
    });

    test('前の形の JSON のバックアップも読める', () {
      final backup = service.decode(utf8.encode(backupOf().toJson()));
      expect(backup.countOf('books'), 1);
      expect(backup.images, isEmpty);
    });

    test('読めないファイルは理由ごとにエラーにする', () {
      Matcher error(BackupFormatError kind) => throwsA(
        isA<BackupFormatException>().having((e) => e.error, 'error', kind),
      );
      // 文字として読めない
      expect(
        () => service.decode([0xff, 0xfe, 0x00]),
        error(BackupFormatError.notJson),
      );
      // backup.json の入っていない ZIP
      final other = ZipEncoder().encodeBytes(
        Archive()..addFile(ArchiveFile.string('readme.txt', 'x')),
      );
      expect(() => service.decode(other), error(BackupFormatError.notBackup));
    });

    test('画像のフォルダの外を指す名前のファイルは読み込まない', () {
      final archive = Archive()
        ..addFile(ArchiveFile.string('backup.json', backupOf().toJson()))
        ..addFile(ArchiveFile.bytes('memo_images/ok.jpg', [1]))
        ..addFile(ArchiveFile.bytes('memo_images/../evil.jpg', [2]))
        ..addFile(ArchiveFile.bytes('other/x.jpg', [3]));

      final backup = service.decode(ZipEncoder().encodeBytes(archive));

      expect(backup.images.keys, ['ok.jpg']);
    });

    test('画像の無いバックアップ（前の形の JSON）で復元すると、今の画像は消える', () async {
      await _insertSampleData(helper, storage, covers);

      await service.restore(service.decode(utf8.encode(backupOf().toJson())));

      expect(await imageFiles(), isEmpty);
      expect(await helper.queryAllMemoImageFileNames(), isEmpty);
      expect(await coverFiles(), isEmpty);
    });
  });
}
