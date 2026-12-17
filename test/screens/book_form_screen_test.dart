import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/book_search_result.dart';
import 'package:book_manager/providers/book_search_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/screens/book_form_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 追加された本を記録するだけのNotifier（DBに触れない）
class _FakeBooksNotifier extends BooksNotifier {
  final added = <({String title, ReadingStatus status, int? price})>[];

  @override
  Future<List<Book>> build() async => [];

  @override
  Future<void> addBook({
    required String title,
    required String author,
    String? isbn,
    String? coverUrl,
    ReadingStatus status = ReadingStatus.tsundoku,
    DateTime? startedAt,
    DateTime? completedAt,
    int? rating,
    int? price,
  }) async {
    added.add((title: title, status: status, price: price));
  }
}

/// 最初から検索結果を返すNotifier（ネットワークに触れない）
class _FakeBookSearchNotifier extends BookSearchNotifier {
  @override
  Future<List<BookSearchResult>> build() async => const [
    BookSearchResult(title: 'こころ', authors: '夏目漱石', price: 1980),
  ];
}

void main() {
  late _FakeBooksNotifier booksNotifier;

  setUp(() {
    booksNotifier = _FakeBooksNotifier();
  });

  Future<void> pumpForm(WidgetTester tester, {Book? book}) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          booksProvider.overrideWith(() => booksNotifier),
          bookSearchProvider.overrideWith(_FakeBookSearchNotifier.new),
        ],
        child: MaterialApp(home: BookFormScreen(book: book)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Set<ReadingStatus> selectedStatus(WidgetTester tester) {
    return tester
        .widget<SegmentedButton<ReadingStatus>>(
          find.byType(SegmentedButton<ReadingStatus>),
        )
        .selected;
  }

  Finder priceField() => find.widgetWithText(TextFormField, '価格');

  testWidgets('新規登録の初期ステータスは積読', (WidgetTester tester) async {
    await pumpForm(tester);

    expect(selectedStatus(tester), {ReadingStatus.tsundoku});
  });

  testWidgets('編集時は本のステータスと価格を表示する', (WidgetTester tester) async {
    await pumpForm(
      tester,
      book: Book(
        id: 'x',
        title: 'こころ',
        author: '',
        status: ReadingStatus.wishlist,
        createdAt: DateTime(2026),
        price: 880,
      ),
    );

    expect(selectedStatus(tester), {ReadingStatus.wishlist});
    expect(
      find.descendant(of: priceField(), matching: find.text('880')),
      findsOneWidget,
    );
  });

  testWidgets('価格を入力して保存すると数値で登録する', (WidgetTester tester) async {
    await pumpForm(tester);

    await tester.enterText(find.widgetWithText(TextFormField, 'タイトル *'), 'こころ');
    await tester.enterText(priceField(), '1980');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(booksNotifier.added.single.title, 'こころ');
    expect(booksNotifier.added.single.status, ReadingStatus.tsundoku);
    expect(booksNotifier.added.single.price, 1980);
  });

  testWidgets('価格が空なら未入力として登録する', (WidgetTester tester) async {
    await pumpForm(tester);

    await tester.enterText(find.widgetWithText(TextFormField, 'タイトル *'), 'こころ');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(booksNotifier.added.single.price, isNull);
  });

  testWidgets('価格欄は数字以外を受け付けない', (WidgetTester tester) async {
    await pumpForm(tester);

    await tester.enterText(priceField(), '1,980円');

    expect(
      find.descendant(of: priceField(), matching: find.text('1980')),
      findsOneWidget,
    );
  });

  testWidgets('大きすぎる価格はエラーを表示して保存しない', (WidgetTester tester) async {
    await pumpForm(tester);

    await tester.enterText(find.widgetWithText(TextFormField, 'タイトル *'), 'こころ');
    // int の上限（約 9.2 × 10^18）を超える桁数
    await tester.enterText(priceField(), '99999999999999999999');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('価格が大きすぎます'), findsOneWidget);
    expect(booksNotifier.added, isEmpty);
  });

  testWidgets('書籍検索で選んだ本の価格を自動入力する', (WidgetTester tester) async {
    await pumpForm(tester);

    await tester.tap(find.byTooltip('書籍を検索'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('こころ'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: priceField(), matching: find.text('1980')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.widgetWithText(TextFormField, 'タイトル *'),
        matching: find.text('こころ'),
      ),
      findsOneWidget,
    );
  });
}
