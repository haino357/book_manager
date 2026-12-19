import 'dart:io';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/book_memo.dart';
import 'package:book_manager/models/memo_image.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/purchase_info_provider.dart';
import 'package:book_manager/screens/book_detail_screen.dart';
import 'package:book_manager/widgets/memo_image_thumbnail.dart';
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
  String? comment,
  List<String> images = const [],
}) {
  return BookMemo(
    id: id,
    bookId: _book.id,
    type: type,
    content: content,
    page: page,
    section: section,
    isCompleted: isCompleted,
    comment: comment,
    images: [
      for (final (i, name) in images.indexed)
        MemoImage(
          id: i + 1,
          memoId: id,
          fileName: name,
          sortOrder: i,
          createdAt: DateTime(2026),
        ),
    ],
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
        memoImageDirectoryProvider.overrideWith(
          (ref) async => Directory.systemTemp,
        ),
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
    expect(
      find.textContaining(
        '${MemoType.quote.icon} ${MemoType.quote.displayName}',
      ),
      findsNothing,
    );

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
      _memo(1, MemoType.note, '一文', page: 42),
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

  testWidgets('引用は左に線の付いた引用文の下に、コメントとページ・章を出す', (tester) async {
    await _pumpDetail(tester, [
      _memo(
        1,
        MemoType.quote,
        '向上心のないものは馬鹿だ',
        page: 123,
        section: '下 先生と遺書',
        comment: '先生に返ってくる言葉',
      ),
      _memo(2, MemoType.quote, 'コメントの無い引用'),
    ]);

    expect(find.text(_groupLabel(MemoType.quote, '2')), findsOneWidget);
    // 引用文はページの前置きを付けず、そのまま出す
    final quote = find.text('向上心のないものは馬鹿だ');
    final comment = find.text('先生に返ってくる言葉');
    final source = find.text('p.123・下 先生と遺書');
    expect(quote, findsOneWidget);
    expect(comment, findsOneWidget);
    expect(source, findsOneWidget);
    double top(Finder finder) => tester.getTopLeft(finder).dy;
    expect(top(quote), lessThan(top(comment)));
    expect(top(comment), lessThan(top(source)));

    // 引用文の左の線（テーマの primary の色）
    final box = tester.widget<Container>(
      find.ancestor(of: quote, matching: find.byType(Container)).first,
    );
    final border = (box.decoration! as BoxDecoration).border! as Border;
    final context = tester.element(quote);
    expect(border.left.color, Theme.of(context).colorScheme.primary);

    // コメントもページも無い引用は、引用文だけ
    expect(find.text('コメントの無い引用'), findsOneWidget);
  });

  testWidgets('「引用を追加」で、引用を選んだメモの追加画面を開く', (tester) async {
    await _pumpDetail(tester, []);

    await tester.tap(find.text(AppStrings.addQuote));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.addMemo), findsWidgets);
    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(
        ChoiceChip,
        '${MemoType.quote.icon} ${MemoType.quote.displayName}',
      ),
    );
    expect(chip.selected, isTrue);
    expect(find.text(AppStrings.memoCommentLabel), findsOneWidget);
  });

  testWidgets('写真の付いたメモはサムネイルを出し、タップで全画面に開く', (tester) async {
    await _pumpDetail(tester, [
      _memo(1, MemoType.note, '', images: ['a.jpg', 'b.jpg']),
      _memo(2, MemoType.quote, '一文', images: ['c.jpg']),
    ]);

    // 写真だけのメモは、空の本文を出さない
    expect(find.byType(MemoImageStrip), findsNWidgets(2));
    expect(find.bySemanticsLabel(AppStrings.memoImageOpen(2)), findsOneWidget);

    await tester.tap(find.bySemanticsLabel(AppStrings.memoImageOpen(2)));
    await tester.pumpAndSettle();

    expect(find.byType(MemoImageViewer), findsOneWidget);
    expect(find.text(AppStrings.memoImagePosition(2, 2)), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);

    // 左右にめくれる
    await tester.fling(find.byType(PageView), const Offset(600, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.memoImagePosition(1, 2)), findsOneWidget);

    await tester.tap(find.byTooltip(AppStrings.close));
    await tester.pumpAndSettle();
    expect(find.byType(MemoImageViewer), findsNothing);
  });
}
