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
}
