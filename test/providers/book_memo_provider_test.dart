import 'package:book_manager/models/book_memo.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:book_manager/repositories/book_memo_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// メモをメモリ上に持つリポジトリ（DB に触れない）
class _FakeBookMemoRepository implements BookMemoRepository {
  final memos = <BookMemo>[];
  int calls = 0;

  @override
  Future<List<BookMemo>> getMemosByBookId(String bookId) async {
    calls++;
    return memos.where((m) => m.bookId == bookId).toList();
  }

  @override
  Future<BookMemo> addMemo({
    required String bookId,
    required MemoType type,
    required String content,
    int? page,
    String? section,
    bool? isCompleted,
    String? comment,
  }) async {
    final memo = BookMemo(
      id: memos.length + 1,
      bookId: bookId,
      type: type,
      content: content,
      page: page,
      section: section,
      isCompleted: isCompleted,
      comment: comment,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    memos.add(memo);
    return memo;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeBookMemoRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = _FakeBookMemoRepository();
    container = ProviderContainer(
      overrides: [bookMemoRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
  });

  test('bookMemosProvider は指定した本のメモを返す', () async {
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

    final memos = await container.read(bookMemosProvider('book-1').future);
    expect(memos.map((m) => m.content), ['A']);
  });

  test('メモを追加しても invalidate するまでは前の結果、invalidate で最新になる', () async {
    final subscription = container.listen(
      bookMemosProvider('book-1'),
      (_, _) {},
    );
    addTearDown(subscription.close);
    expect(await container.read(bookMemosProvider('book-1').future), isEmpty);

    await repository.addMemo(
      bookId: 'book-1',
      type: MemoType.quote,
      content: '一文',
    );
    expect(await container.read(bookMemosProvider('book-1').future), isEmpty);

    container.invalidate(bookMemosProvider('book-1'));
    final memos = await container.read(bookMemosProvider('book-1').future);
    expect(memos.map((m) => m.content), ['一文']);
    expect(repository.calls, 2);
  });
}
