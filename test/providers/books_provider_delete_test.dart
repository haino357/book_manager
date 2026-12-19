import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/repositories/book_memo_repository.dart';
import 'package:book_manager/repositories/book_repository.dart';
import 'package:book_manager/repositories/reading_history_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// 呼び出しを順に記録する（DB に触れない）
final _calls = <String>[];

class _FakeBookRepository implements BookRepository {
  final books = [
    Book(
      id: 'a',
      title: 'こころ',
      author: '',
      status: ReadingStatus.tsundoku,
      createdAt: DateTime(2026),
    ),
  ];

  @override
  Future<List<Book>> getAllBooks() async => [...books];

  @override
  Future<void> deleteBook(String id) async {
    _calls.add('deleteBook $id');
    books.removeWhere((b) => b.id == id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHistoryRepository implements ReadingHistoryRepository {
  @override
  Future<void> deleteHistoriesByBookId(String bookId) async {
    _calls.add('deleteHistories $bookId');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMemoRepository implements BookMemoRepository {
  _FakeMemoRepository({this.fail = false});

  final bool fail;

  @override
  Future<void> cleanUpImageFiles() async {
    _calls.add('cleanUpImageFiles');
    if (fail) {
      throw Exception('cleanup failed');
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(_calls.clear);

  ProviderContainer containerWith(_FakeMemoRepository memoRepository) {
    final container = ProviderContainer(
      overrides: [
        bookRepositoryProvider.overrideWithValue(_FakeBookRepository()),
        readingHistoryRepositoryProvider.overrideWithValue(
          _FakeHistoryRepository(),
        ),
        bookMemoRepositoryProvider.overrideWithValue(memoRepository),
        tagIdsByBookProvider.overrideWith((ref) async => {}),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('本を消したあと、メモに付けていた画像のファイルを片付ける', () async {
    final container = containerWith(_FakeMemoRepository());
    await container.read(booksProvider.future);

    await container.read(booksProvider.notifier).deleteBook('a');

    expect(_calls, ['deleteHistories a', 'deleteBook a', 'cleanUpImageFiles']);
    expect(await container.read(booksProvider.future), isEmpty);
  });

  test('画像の片付けに失敗しても、本の削除は終わる', () async {
    final container = containerWith(_FakeMemoRepository(fail: true));
    await container.read(booksProvider.future);

    await container.read(booksProvider.notifier).deleteBook('a');

    expect(await container.read(booksProvider.future), isEmpty);
  });
}
