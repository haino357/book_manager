import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/screens/book_detail_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pumpDetail(WidgetTester tester, Book book) async {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bookByIdProvider(book.id).overrideWith((ref) async => book),
        bookMemosProvider(book.id).overrideWith((ref) async => []),
        readingHistoriesProvider(book.id).overrideWith((ref) async => []),
      ],
      child: MaterialApp(home: BookDetailScreen(bookId: book.id)),
    ),
  );
  await tester.pumpAndSettle();
}

Book _book({int? price}) {
  return Book(
    id: 'x',
    title: 'こころ',
    author: '夏目漱石',
    status: ReadingStatus.tsundoku,
    createdAt: DateTime(2026),
    price: price,
  );
}

/// 詳細情報の「価格」行に表示されている値
Finder _priceValue(String value) {
  return find.descendant(
    of: find.ancestor(of: find.text('価格'), matching: find.byType(Row)).first,
    matching: find.text(value),
  );
}

void main() {
  testWidgets('価格を3桁区切りの円で表示する', (WidgetTester tester) async {
    await _pumpDetail(tester, _book(price: 12800));

    expect(_priceValue('¥12,800'), findsOneWidget);
  });

  testWidgets('価格が未入力なら未設定と表示する', (WidgetTester tester) async {
    await _pumpDetail(tester, _book());

    expect(_priceValue('未設定'), findsOneWidget);
  });

  testWidgets('積読を含む4つのステータスを切り替えられる', (WidgetTester tester) async {
    await _pumpDetail(tester, _book());

    final button = tester.widget<SegmentedButton<ReadingStatus>>(
      find.byType(SegmentedButton<ReadingStatus>),
    );
    expect(button.selected, {ReadingStatus.tsundoku});
    expect(button.segments.map((s) => s.value), ReadingStatus.values);
  });
}
