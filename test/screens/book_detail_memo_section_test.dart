import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/book_memo.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/purchase_info_provider.dart';
import 'package:book_manager/screens/book_detail_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class _FakeBooksNotifier extends BooksNotifier {
  _FakeBooksNotifier(this.book);
  final Book book;

  @override
  Future<List<Book>> build() async => [book];
}

final _book = Book(
  id: 'x',
  title: 'こころ',
  author: '夏目漱石',
  status: ReadingStatus.reading,
  createdAt: DateTime(2026),
);

BookMemo _memo(
  int id,
  MemoType type,
  String content, {
  int? page,
  String? section,
  bool? isCompleted,
}) {
  return BookMemo(
    id: id,
    bookId: _book.id,
    type: type,
    content: content,
    page: page,
    section: section,
    isCompleted: isCompleted,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );
}

Future<void> _pumpDetail(WidgetTester tester, List<BookMemo> memos) async {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        booksProvider.overrideWith(() => _FakeBooksNotifier(_book)),
        bookMemosProvider(_book.id).overrideWith((ref) async => memos),
        readingHistoriesProvider(_book.id).overrideWith((ref) async => []),
        purchaseInfosProvider(_book.id).overrideWith((ref) async => []),
      ],
      child: MaterialApp(home: BookDetailScreen(bookId: _book.id)),
    ),
  );
  await tester.pumpAndSettle();
}

String _groupLabel(MemoType type, String count) =>
    '${type.icon} ${type.displayName} ($count)';

void main() {
  testWidgets('メモが無ければ「メモはまだありません」', (tester) async {
    await _pumpDetail(tester, []);

    expect(find.text(AppStrings.memosTitle(0)), findsOneWidget);
    expect(find.text(AppStrings.noMemos), findsOneWidget);
  });

  testWidgets('メモを種類ごとにまとめ、種類の順（読書メモ → … → TODO）に並べる', (tester) async {
    await _pumpDetail(tester, [
      _memo(1, MemoType.review, '感想1'),
      _memo(2, MemoType.note, 'メモ1'),
      _memo(3, MemoType.review, '感想2'),
    ]);

    expect(find.text(AppStrings.memosTitle(3)), findsOneWidget);
    expect(find.text(AppStrings.noMemos), findsNothing);
    final noteLabel = find.text(_groupLabel(MemoType.note, '1'));
    final reviewLabel = find.text(_groupLabel(MemoType.review, '2'));
    expect(noteLabel, findsOneWidget);
    expect(reviewLabel, findsOneWidget);
    // メモの無い種類の見出しは出さない
    expect(find.textContaining(MemoType.quote.displayName), findsNothing);

    double top(Finder finder) => tester.getTopLeft(finder).dy;
    expect(top(noteLabel), lessThan(top(find.textContaining('メモ1'))));
    expect(top(find.textContaining('メモ1')), lessThan(top(reviewLabel)));
    expect(top(reviewLabel), lessThan(top(find.textContaining('感想1'))));
    expect(
      top(find.textContaining('感想1')),
      lessThan(top(find.textContaining('感想2'))),
    );
  });

  testWidgets('TODO にはチェックを出し、見出しに完了数/全体を出す', (tester) async {
    await _pumpDetail(tester, [
      _memo(1, MemoType.action, '友人に勧める', isCompleted: true),
      _memo(2, MemoType.action, '続編を買う', isCompleted: false),
      _memo(3, MemoType.note, 'ふつうのメモ'),
    ]);

    expect(find.text(_groupLabel(MemoType.action, '1/2')), findsOneWidget);
    final checkboxes = tester.widgetList<Checkbox>(find.byType(Checkbox));
    expect(checkboxes.map((c) => c.value), [true, false]);
  });

  testWidgets('ページ番号があれば「p.XX」、章だけなら「章: 」を前に付ける', (tester) async {
    await _pumpDetail(tester, [
      _memo(1, MemoType.quote, '一文', page: 42),
      _memo(2, MemoType.summary, 'まとめ', section: '第一章'),
      _memo(3, MemoType.summary, '両方', page: 7, section: '第二章'),
      _memo(4, MemoType.note, '何もなし'),
    ]);

    expect(find.textContaining('p.42 一文'), findsOneWidget);
    expect(find.textContaining('第一章: まとめ'), findsOneWidget);
    // ページ番号と章の両方があればページ番号を優先する
    expect(find.textContaining('p.7 両方'), findsOneWidget);
    expect(find.textContaining('第二章'), findsNothing);
    expect(find.textContaining('何もなし'), findsOneWidget);
    expect(find.textContaining('p.null'), findsNothing);
  });
}
