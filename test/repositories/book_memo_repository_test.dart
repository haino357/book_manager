import 'dart:io';

import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/book_memo.dart';
import 'package:book_manager/repositories/book_memo_repository.dart';
import 'package:book_manager/services/memo_image_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late String dbPath;
  late Directory tempDir;
  late BookMemoRepository repository;
  late Directory imageBase;
  late MemoImageStorage storage;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // テストファイルは並列実行されるため、ファイルごとに別のディレクトリを使う
    tempDir = await Directory.systemTemp.createTemp('book_memo_repo_test');
    await databaseFactory.setDatabasesPath(tempDir.path);
  });

  tearDownAll(() async {
    await tempDir.delete(recursive: true);
  });

  setUp(() async {
    await DatabaseHelper.resetForTest();
    dbPath = join(await getDatabasesPath(), 'book_manager.db');
    await deleteDatabase(dbPath);
    imageBase = await tempDir.createTemp('images');
    storage = MemoImageStorage(baseDirectory: () async => imageBase);
    repository = BookMemoRepository(imageStorage: storage);
    for (final id in ['book-1', 'book-2']) {
      await DatabaseHelper().insert({
        'id': id,
        'title': id,
        'status': 0,
        'created_at': 0,
      });
    }
  });

  tearDown(() async {
    await DatabaseHelper.resetForTest();
    await deleteDatabase(dbPath);
  });

  test('addMemo は全ての項目を保存し、採番された ID を返す', () async {
    final before = DateTime.now();
    final memo = await repository.addMemo(
      bookId: 'book-1',
      type: MemoType.action,
      content: '感想を書く',
      page: 10,
      section: '第一章',
      isCompleted: false,
    );

    expect(memo.id, greaterThan(0));
    final rows = await (await DatabaseHelper().database).query(
      DatabaseHelper.bookMemosTable,
    );
    final row = rows.single;
    expect(row['id'], memo.id);
    expect(row['book_id'], 'book-1');
    expect(row['type'], MemoType.action.value);
    expect(row['content'], '感想を書く');
    expect(row['page'], 10);
    expect(row['section'], '第一章');
    expect(row['is_completed'], 0);
    expect(
      row['created_at']! as int,
      greaterThanOrEqualTo(before.millisecondsSinceEpoch),
    );
    expect(row['updated_at'], row['created_at']);
  });

  test('getMemosByBookId は指定した本のメモだけを返す', () async {
    await repository.addMemo(
      bookId: 'book-1',
      type: MemoType.note,
      content: 'A',
    );
    await repository.addMemo(
      bookId: 'book-2',
      type: MemoType.note,
      content: 'B',
    );
    await repository.addMemo(
      bookId: 'book-1',
      type: MemoType.quote,
      content: 'C',
    );

    final memos = await repository.getMemosByBookId('book-1');
    expect(memos.map((m) => m.content), unorderedEquals(['A', 'C']));
    expect(memos.every((m) => m.bookId == 'book-1'), isTrue);
    expect(await repository.getMemosByBookId('none'), isEmpty);
  });

  test('updateMemo は内容を変え、更新日時を新しくする', () async {
    final memo = await repository.addMemo(
      bookId: 'book-1',
      type: MemoType.note,
      content: '前',
    );
    // 更新日時が変わったことを確かめるため、作成日時を過去にしておく
    final old = memo.copyWith(updatedAt: DateTime(2020));

    final updated = await repository.updateMemo(
      old.copyWith(content: '後', page: 5),
    );

    expect(updated.updatedAt.isAfter(DateTime(2020)), isTrue);
    final saved = (await repository.getMemosByBookId('book-1')).single;
    expect(saved.content, '後');
    expect(saved.page, 5);
    expect(saved.updatedAt, isNot(DateTime(2020)));
    expect(
      saved.updatedAt.millisecondsSinceEpoch,
      updated.updatedAt.millisecondsSinceEpoch,
    );
  });

  test('deleteMemo は対象のメモだけを消す', () async {
    final a = await repository.addMemo(
      bookId: 'book-1',
      type: MemoType.note,
      content: 'A',
    );
    await repository.addMemo(
      bookId: 'book-1',
      type: MemoType.note,
      content: 'B',
    );

    await repository.deleteMemo(a.id);

    final memos = await repository.getMemosByBookId('book-1');
    expect(memos.map((m) => m.content), ['B']);
  });

  test('deleteMemosByBookId は対象の本のメモを全て消す', () async {
    for (final content in ['A', 'B']) {
      await repository.addMemo(
        bookId: 'book-1',
        type: MemoType.note,
        content: content,
      );
    }
    await repository.addMemo(
      bookId: 'book-2',
      type: MemoType.note,
      content: 'C',
    );

    await repository.deleteMemosByBookId('book-1');

    expect(await repository.getMemosByBookId('book-1'), isEmpty);
    expect(await repository.getMemosByBookId('book-2'), hasLength(1));
  });

  test('本を削除するとその本のメモも消える', () async {
    await repository.addMemo(
      bookId: 'book-1',
      type: MemoType.note,
      content: 'A',
    );

    await DatabaseHelper().delete('book-1');

    expect(await repository.getMemosByBookId('book-1'), isEmpty);
  });

  group('メモの画像', () {
    /// 撮った・選んだ写真の代わりの一時ファイル
    Future<String> tempImage(String name) async {
      final file = File(join(tempDir.path, name));
      await file.writeAsBytes([1, 2, 3]);
      return file.path;
    }

    Future<List<String>> filesInFolder() async {
      final dir = await storage.directory();
      return [for (final entity in dir.listSync()) basename(entity.path)]
        ..sort();
    }

    test('画像をアプリのフォルダに写し、並び順どおりにメモに付ける', () async {
      final memo = await repository.addMemo(
        bookId: 'book-1',
        type: MemoType.note,
        content: '',
      );
      final first = await repository.saveImageFile(await tempImage('a.jpg'));
      final second = await repository.saveImageFile(await tempImage('b.JPG'));
      expect(first, endsWith('.jpg'));
      expect(second, endsWith('.jpg'));
      expect(first, isNot(second));

      await repository.setImages(memo.id, [second, first]);

      final memos = await repository.getMemosByBookId('book-1');
      expect(memos.single.images.map((i) => i.fileName), [second, first]);
      expect(memos.single.images.map((i) => i.sortOrder), [0, 1]);
      expect(await filesInFolder(), ([first, second]..sort()));
      // 画像の無いメモ・ほかの本のメモには付かない
      await repository.addMemo(
        bookId: 'book-2',
        type: MemoType.note,
        content: 'x',
      );
      final others = await repository.getMemosByBookId('book-2');
      expect(others.single.images, isEmpty);
    });

    test('画像を外すと、使わなくなったファイルも消える', () async {
      final memo = await repository.addMemo(
        bookId: 'book-1',
        type: MemoType.note,
        content: 'x',
      );
      final keep = await repository.saveImageFile(await tempImage('a.jpg'));
      final remove = await repository.saveImageFile(await tempImage('b.jpg'));
      await repository.setImages(memo.id, [keep, remove]);

      await repository.setImages(memo.id, [keep]);

      final memos = await repository.getMemosByBookId('book-1');
      expect(memos.single.images.map((i) => i.fileName), [keep]);
      expect(await filesInFolder(), [keep]);
    });

    test('メモを消すと、付けていた画像の行とファイルも消える', () async {
      final memo = await repository.addMemo(
        bookId: 'book-1',
        type: MemoType.note,
        content: 'x',
      );
      final other = await repository.addMemo(
        bookId: 'book-1',
        type: MemoType.note,
        content: 'y',
      );
      final gone = await repository.saveImageFile(await tempImage('a.jpg'));
      final kept = await repository.saveImageFile(await tempImage('b.jpg'));
      await repository.setImages(memo.id, [gone]);
      await repository.setImages(other.id, [kept]);

      await repository.deleteMemo(memo.id);

      final rows = await (await DatabaseHelper().database).query(
        DatabaseHelper.memoImagesTable,
      );
      expect(rows.map((r) => r['path']), [kept]);
      expect(await filesInFolder(), [kept]);
    });

    test('本を消すとメモの画像の行も消え、片付けるとファイルも消える', () async {
      final memo = await repository.addMemo(
        bookId: 'book-1',
        type: MemoType.note,
        content: 'x',
      );
      final image = await repository.saveImageFile(await tempImage('a.jpg'));
      await repository.setImages(memo.id, [image]);

      await DatabaseHelper().delete('book-1');
      await repository.cleanUpImageFiles();

      final rows = await (await DatabaseHelper().database).query(
        DatabaseHelper.memoImagesTable,
      );
      expect(rows, isEmpty);
      expect(await filesInFolder(), isEmpty);
    });
  });
}
