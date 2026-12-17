import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/screens/home_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class _FakeBooksNotifier extends BooksNotifier {
  _FakeBooksNotifier(this._books);
  final List<Book> _books;

  @override
  Future<List<Book>> build() async => _books;
}

Book _book(String id, ReadingStatus status, {int? price}) {
  return Book(
    id: id,
    title: id,
    author: '',
    status: status,
    createdAt: DateTime(2026),
    price: price,
  );
}

Widget _buildApp(List<Book> books) {
  return ProviderScope(
    overrides: [booksProvider.overrideWith(() => _FakeBooksNotifier(books))],
    child: const MaterialApp(home: HomeScreen()),
  );
}

void main() {
  testWidgets('積読フィルターを選ぶと積読の冊数と合計金額を表示する', (WidgetTester tester) async {
    await tester.pumpWidget(
      _buildApp([
        _book('積読1', ReadingStatus.tsundoku, price: 1980),
        _book('積読2', ReadingStatus.tsundoku, price: 880),
        _book('積読3', ReadingStatus.tsundoku),
        // 積読以外は合計に含めない
        _book('読了', ReadingStatus.completed, price: 5000),
      ]),
    );
    await tester.pumpAndSettle();

    // 全て表示中はサマリーを出さない
    expect(find.byType(TsundokuSummary), findsNothing);

    await tester.tap(find.widgetWithText(FilterChip, '積読'));
    await tester.pumpAndSettle();

    expect(find.text('積読: 3冊 / 合計 ¥2,860'), findsOneWidget);
    expect(find.text('価格未入力の1冊は合計に含みません'), findsOneWidget);
  });

  testWidgets('全ての積読に価格があれば注記を出さない', (WidgetTester tester) async {
    await tester.pumpWidget(
      _buildApp([_book('積読1', ReadingStatus.tsundoku, price: 1200)]),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilterChip, '積読'));
    await tester.pumpAndSettle();

    expect(find.text('積読: 1冊 / 合計 ¥1,200'), findsOneWidget);
    expect(find.textContaining('価格未入力'), findsNothing);
  });
}
