import 'dart:io';

import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/repositories/book_repository.dart';
import 'package:book_manager/repositories/tag_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late String dbPath;
  late Directory tempDir;
  late BookRepository bookRepository;
  late TagRepository repository;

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
    bookRepository = BookRepository();
    repository = TagRepository();
  });

  tearDown(() async {
    await DatabaseHelper.resetForTest();
    await deleteDatabase(dbPath);
  });

  test('タグを追加すると、名前順・本の冊数付きで取得できる', () async {
    final novel = await repository.addTag('小説');
    final tech = await repository.addTag('  技術書 ');
    await repository.addTag('Business');
    final book1 = await bookRepository.addBook(title: 'A', author: '');
    final book2 = await bookRepository.addBook(title: 'B', author: '');
    await repository.setBookTags(book1.id, [novel.id, tech.id]);
    await repository.setBookTags(book2.id, [novel.id]);

    final tags = await repository.getAllTags();

    expect(tech.name, '技術書');
    expect(tags.map((t) => (t.tag.name, t.bookCount)), [
      ('Business', 0),
      ('小説', 2),
      ('技術書', 1),
    ]);
  });

  test('同じ名前のタグは大文字・小文字を区別せずに追加できない', () async {
    final existing = await repository.addTag('Business');

    await expectLater(
      repository.addTag(' business '),
      throwsA(
        isA<DuplicateTagNameException>().having(
          (e) => e.existing.id,
          'existing.id',
          existing.id,
        ),
      ),
    );
    expect(await repository.getAllTags(), hasLength(1));
  });

  test('名前を変えられる。ほかのタグと同じ名前には変えられない', () async {
    final novel = await repository.addTag('小説');
    await repository.addTag('技術書');

    final renamed = await repository.renameTag(novel, '文学');
    // 自分自身の大文字・小文字だけを変えるのはよい
    final ai = await repository.addTag('ai');
    await repository.renameTag(ai, 'AI');

    expect(renamed.name, '文学');
    expect((await repository.getAllTags()).map((t) => t.tag.name), [
      'AI',
      '技術書',
      '文学',
    ]);
    await expectLater(
      repository.renameTag(renamed, '技術書'),
      throwsA(isA<DuplicateTagNameException>()),
    );
  });

  test('本のタグを置き換えられ、本ごとのタグIDの一覧を取得できる', () async {
    final novel = await repository.addTag('小説');
    final tech = await repository.addTag('技術書');
    final book = await bookRepository.addBook(title: 'A', author: '');

    await repository.setBookTags(book.id, [novel.id, tech.id, novel.id]);
    expect((await repository.getTagsByBookId(book.id)).map((t) => t.name), [
      '小説',
      '技術書',
    ]);

    await repository.setBookTags(book.id, [tech.id]);
    expect(await repository.getTagIdsByBook(), {
      book.id: {tech.id},
    });

    await repository.setBookTags(book.id, []);
    expect(await repository.getTagsByBookId(book.id), isEmpty);
    expect(await repository.getTagIdsByBook(), isEmpty);
  });

  test('タグを削除すると本から外れる。本は残る', () async {
    final novel = await repository.addTag('小説');
    final tech = await repository.addTag('技術書');
    final book = await bookRepository.addBook(title: 'A', author: '');
    await repository.setBookTags(book.id, [novel.id, tech.id]);

    await repository.deleteTag(novel.id);

    expect((await repository.getTagsByBookId(book.id)).map((t) => t.name), [
      '技術書',
    ]);
    expect(await bookRepository.getBookById(book.id), isNotNull);
  });

  test('本を削除するとタグとの紐付けも消え、タグは残る', () async {
    final novel = await repository.addTag('小説');
    final book = await bookRepository.addBook(title: 'A', author: '');
    await repository.setBookTags(book.id, [novel.id]);

    await bookRepository.deleteBook(book.id);

    expect(await repository.getTagIdsByBook(), isEmpty);
    final tags = await repository.getAllTags();
    expect(tags.single.tag.name, '小説');
    expect(tags.single.bookCount, 0);
  });

  group('複数の本にまとめて付ける・外す', () {
    test('付けるタグは全ての本に付き、すでに付いている本でも重複しない', () async {
      final manga = await repository.addTag('漫画');
      final books = [
        for (final title in ['1巻', '2巻', '3巻'])
          await bookRepository.addBook(title: title, author: ''),
      ];
      await repository.setBookTags(books[0].id, [manga.id]);

      await repository.updateTagsOfBooks(
        bookIds: books.map((b) => b.id),
        add: [manga.id],
      );

      final tags = await repository.getAllTags();
      expect(tags.single.bookCount, 3);
      for (final book in books) {
        expect((await repository.getTagsByBookId(book.id)).map((t) => t.id), [
          manga.id,
        ]);
      }
    });

    test('外すタグは全ての本から外れ、触っていないタグとほかの本は残る', () async {
      final manga = await repository.addTag('漫画');
      final done = await repository.addTag('完結済み');
      final favorite = await repository.addTag('お気に入り');
      final vol1 = await bookRepository.addBook(title: '1巻', author: '');
      final vol2 = await bookRepository.addBook(title: '2巻', author: '');
      final other = await bookRepository.addBook(title: '別の本', author: '');
      await repository.setBookTags(vol1.id, [manga.id, favorite.id]);
      await repository.setBookTags(vol2.id, [manga.id]);
      await repository.setBookTags(other.id, [manga.id]);

      await repository.updateTagsOfBooks(
        bookIds: [vol1.id, vol2.id],
        add: [done.id],
        remove: [manga.id],
      );

      final byBook = await repository.getTagIdsByBook();
      expect(byBook[vol1.id], {done.id, favorite.id});
      expect(byBook[vol2.id], {done.id});
      expect(byBook[other.id], {manga.id});
    });

    test('途中で失敗したら、どの本も変えない', () async {
      final manga = await repository.addTag('漫画');
      final vol1 = await bookRepository.addBook(title: '1巻', author: '');
      await repository.setBookTags(vol1.id, [manga.id]);

      // 存在しないタグを付けようとすると外部キーで失敗する
      await expectLater(
        repository.updateTagsOfBooks(
          bookIds: [vol1.id],
          add: [9999],
          remove: [manga.id],
        ),
        throwsA(anything),
      );

      expect((await repository.getTagIdsByBook())[vol1.id], {manga.id});
    });
  });
}
