import 'dart:math';

import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/random_provider.dart';
import 'package:book_manager/screens/next_to_read_screen.dart';
import 'package:book_manager/widgets/next_to_read.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 本をメモリ上で持ち、「次に読む」の操作とステータスの変更を反映する（DB に触れない）
class _FakeBooksNotifier extends BooksNotifier {
  _FakeBooksNotifier(List<Book> books) : books = [...books];
  List<Book> books;

  @override
  Future<List<Book>> build() async => books;

  void _set(List<Book> next) {
    books = next;
    state = AsyncData(next);
  }

  @override
  Future<void> reorderNextToRead(List<Book> ordered) async {
    final orders = {for (final (i, b) in ordered.indexed) b.id: i + 1};
    _set([
      for (final b in books)
        orders.containsKey(b.id) ? b.copyWith(nextOrder: orders[b.id]) : b,
    ]);
  }

  @override
  Future<void> toggleNextToRead(Book book) async {
    final remaining = [
      for (final b in books)
        if (b.isInNextToRead && b.id != book.id) b,
    ]..sort((a, b) => a.nextOrder!.compareTo(b.nextOrder!));
    final orders = {for (final (i, b) in remaining.indexed) b.id: i + 1};
    _set([
      for (final b in books)
        b.copyWith(nextOrder: b.id == book.id ? null : orders[b.id]),
    ]);
  }

  @override
  Future<void> updateBookStatus(String bookId, ReadingStatus status) async {
    _set([
      for (final b in books)
        b.id == bookId ? b.copyWith(status: status, nextOrder: null) : b,
    ]);
  }
}

/// いつも決まった番号を返す乱数（[values] を順に使う）
class _SequenceRandom implements Random {
  _SequenceRandom(this.values);
  final List<int> values;
  var _index = 0;

  @override
  int nextInt(int max) => values[_index++ % values.length] % max;

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0;
}

Book _book(String title, ReadingStatus status, {int? nextOrder}) => Book(
  id: title,
  title: title,
  author: '',
  status: status,
  createdAt: DateTime(2026),
  nextOrder: nextOrder,
);

final _books = [
  _book('こころ', ReadingStatus.tsundoku, nextOrder: 2),
  _book('三四郎', ReadingStatus.tsundoku, nextOrder: 1),
  _book('門', ReadingStatus.wishlist, nextOrder: 3),
  _book('草枕', ReadingStatus.tsundoku),
  _book('坊っちゃん', ReadingStatus.completed),
];

late _FakeBooksNotifier _notifier;

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  List<Book>? books,
  Random? random,
}) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _notifier = _FakeBooksNotifier(books ?? _books);
  // 同じテストの中で開き直すときに、前の ProviderScope を残さない
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        booksProvider.overrideWith(() => _notifier),
        randomProvider.overrideWithValue(random ?? _SequenceRandom([0])),
      ],
      child: MaterialApp(home: home),
    ),
  );
  await tester.pumpAndSettle();
}

/// 「次に読む」の順番どおりのタイトル
List<String> _nextTitles() => [
  for (final b in [
    for (final b in _notifier.books)
      if (b.isInNextToRead) b,
  ]..sort((a, b) => a.nextOrder!.compareTo(b.nextOrder!)))
    b.title,
];

void main() {
  group('本棚の「次に読む」の列', () {
    testWidgets('順番どおりに表紙を並べ、先頭に「1番目」の印を付ける', (WidgetTester tester) async {
      await _pump(tester, const Scaffold(body: NextToReadShelf()));

      final labels = [
        for (final title in ['三四郎', 'こころ', '門'])
          tester.getTopLeft(find.byTooltip(title)).dx,
      ];
      expect(labels, orderedEquals([...labels]..sort()));
      expect(find.text('1番目'), findsOneWidget);
      expect(find.bySemanticsLabel('次に読む 1番目「三四郎」'), findsOneWidget);
      expect(find.byTooltip('草枕'), findsNothing);
      expect(find.text('今日の1冊'), findsOneWidget);
    });

    testWidgets('空のときは案内を出し、積読も無ければ何も出さない', (WidgetTester tester) async {
      await _pump(
        tester,
        const Scaffold(body: NextToReadShelf()),
        books: [_book('草枕', ReadingStatus.tsundoku)],
      );
      expect(find.textContaining('「次に読むに追加」を押すと'), findsOneWidget);
      expect(find.text('今日の1冊'), findsOneWidget);

      await _pump(
        tester,
        const Scaffold(body: NextToReadShelf()),
        books: [_book('坊っちゃん', ReadingStatus.completed)],
      );
      expect(find.text('次に読む'), findsNothing);
    });

    testWidgets('「すべて」で一覧画面を開く', (WidgetTester tester) async {
      await _pump(tester, const Scaffold(body: NextToReadShelf()));
      await tester.tap(find.text('すべて'));
      await tester.pumpAndSettle();
      expect(find.byType(NextToReadScreen), findsOneWidget);
    });
  });

  group('「次に読む」の一覧画面', () {
    testWidgets('長押しして動かすと並べ替えられる', (WidgetTester tester) async {
      await _pump(tester, const NextToReadScreen());
      expect(_nextTitles(), ['三四郎', 'こころ', '門']);

      // 先頭の「三四郎」を長押しして、いちばん下まで動かす
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('三四郎')),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
      await gesture.moveBy(const Offset(0, 300));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(_nextTitles(), ['こころ', '門', '三四郎']);
    });

    testWidgets('外すボタンでリストから外す', (WidgetTester tester) async {
      await _pump(tester, const NextToReadScreen());

      await tester.tap(find.byTooltip('次に読むから外す').first);
      await tester.pumpAndSettle();

      expect(_nextTitles(), ['こころ', '門']);
      expect(find.text('三四郎'), findsNothing);
    });

    testWidgets('空のときは案内を出す', (WidgetTester tester) async {
      await _pump(
        tester,
        const NextToReadScreen(),
        books: [_book('草枕', ReadingStatus.tsundoku)],
      );
      expect(find.text('次に読む本はありません'), findsOneWidget);
    });
  });

  group('今日の1冊', () {
    testWidgets('積読から1冊を出し、「別の本」で選び直す', (WidgetTester tester) async {
      // 候補は こころ・三四郎・草枕（未購入・読了は入らない）
      await _pump(
        tester,
        const Scaffold(body: NextToReadShelf()),
        random: _SequenceRandom([2, 0]),
      );
      await tester.tap(find.text('今日の1冊'));
      await tester.pumpAndSettle();

      final dialog = find.byType(TodayPickDialog);
      expect(
        find.descendant(of: dialog, matching: find.text('草枕')),
        findsOneWidget,
      );

      await tester.tap(find.text('別の本'));
      await tester.pumpAndSettle();
      // 直前の草枕を除いた こころ・三四郎 の 0 番目
      expect(
        find.descendant(of: dialog, matching: find.text('こころ')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: dialog, matching: find.text('次に読む 2番目')),
        findsOneWidget,
      );
    });

    testWidgets('「これを読む」で読書中にし、次に読むから外れる', (WidgetTester tester) async {
      await _pump(
        tester,
        const Scaffold(body: NextToReadShelf()),
        random: _SequenceRandom([1]),
      );
      await tester.tap(find.text('今日の1冊'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('これを読む'));
      await tester.pumpAndSettle();

      expect(find.byType(TodayPickDialog), findsNothing);
      final sanshiro = _notifier.books.firstWhere((b) => b.id == '三四郎');
      expect(sanshiro.status, ReadingStatus.reading);
      expect(_nextTitles(), ['こころ', '門']);
      expect(find.text('「三四郎」を読み始めました'), findsOneWidget);
    });

    testWidgets('積読が1冊なら「別の本」は出さない', (WidgetTester tester) async {
      await _pump(
        tester,
        const Scaffold(body: NextToReadShelf()),
        books: [_book('草枕', ReadingStatus.tsundoku)],
      );
      await tester.tap(find.text('今日の1冊'));
      await tester.pumpAndSettle();

      expect(find.text('別の本'), findsNothing);
      expect(find.text('これを読む'), findsOneWidget);
    });
  });
}
