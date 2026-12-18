import 'package:book_manager/models/book.dart';
import 'package:book_manager/widgets/book_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Book _book(ReadingStatus status, {bool isFavorite = false}) {
  return Book(
    id: 'x',
    title: 'こころ',
    author: '夏目漱石',
    status: status,
    createdAt: DateTime(2026),
    isFavorite: isFavorite,
  );
}

Future<void> _pumpCard(
  WidgetTester tester,
  Book book, {
  VoidCallback? onFavoriteToggle,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 180,
            height: 280,
            child: BookCard(book: book, onFavoriteToggle: onFavoriteToggle),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('未購入の本はバッジを表示し、表紙を薄くする', (WidgetTester tester) async {
    await _pumpCard(tester, _book(ReadingStatus.wishlist));

    expect(find.byIcon(Icons.shopping_cart_outlined), findsOneWidget);
    expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, lessThan(1));
  });

  testWidgets('未購入以外の本はバッジを表示しない', (WidgetTester tester) async {
    await _pumpCard(tester, _book(ReadingStatus.tsundoku));

    expect(find.byIcon(Icons.shopping_cart_outlined), findsNothing);
    expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 1);
  });

  testWidgets('ハートボタンでお気に入りを切り替えられる', (WidgetTester tester) async {
    var toggled = 0;
    await _pumpCard(
      tester,
      _book(ReadingStatus.reading),
      onFavoriteToggle: () => toggled++,
    );

    expect(find.byTooltip('お気に入りに追加'), findsOneWidget);
    await tester.tap(find.byTooltip('お気に入りに追加'));
    expect(toggled, 1);
  });

  testWidgets('お気に入りの本は塗りつぶしたハートを表示する', (WidgetTester tester) async {
    await _pumpCard(
      tester,
      _book(ReadingStatus.reading, isFavorite: true),
      onFavoriteToggle: () {},
    );

    expect(find.byIcon(Icons.favorite), findsOneWidget);
    expect(find.byTooltip('お気に入りから外す'), findsOneWidget);
  });

  testWidgets('切り替え先が無ければハートボタンを表示しない', (WidgetTester tester) async {
    await _pumpCard(tester, _book(ReadingStatus.reading));

    expect(find.byIcon(Icons.favorite_border), findsNothing);
  });

  group('読書の進み具合', () {
    Book pagesBook(ReadingStatus status, {int? totalPages}) {
      return Book(
        id: 'x',
        title: 'タイトルが長くて二行になる本のタイトルです',
        author: '夏目漱石',
        status: status,
        createdAt: DateTime(2026),
        startedAt: DateTime(2026, 12),
        totalPages: totalPages,
        currentPage: 120,
      );
    }

    testWidgets('読書中で総ページ数が分かる本はバーと％を表示する', (WidgetTester tester) async {
      await _pumpCard(
        tester,
        pagesBook(ReadingStatus.reading, totalPages: 320),
      );

      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('37%'), findsOneWidget);
      // 読書中は開始日の代わりに％を出す
      expect(find.text('2026/12/01'), findsNothing);
      final bar = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(bar.semanticsLabel, '読書の進み具合');
      expect(bar.semanticsValue, '37%');
    });

    testWidgets('総ページ数が分からない本・読書中以外の本は表示しない', (WidgetTester tester) async {
      await _pumpCard(tester, pagesBook(ReadingStatus.reading));
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.text('2026/12/01'), findsOneWidget);

      await _pumpCard(
        tester,
        pagesBook(ReadingStatus.completed, totalPages: 320),
      );
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });
  });
}
