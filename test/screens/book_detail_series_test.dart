import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/purchase_info_provider.dart';
import 'package:book_manager/screens/book_detail_screen.dart';
import 'package:book_manager/screens/series_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 本をメモリ上に持ち、更新を反映するNotifier（DBに触れない）
class _FakeBooksNotifier extends BooksNotifier {
  _FakeBooksNotifier(this.books);
  List<Book> books;

  @override
  Future<List<Book>> build() async => books;

  @override
  Future<void> updateBook(Book book) async {
    books = [for (final b in books) b.id == book.id ? book : b];
    state = AsyncData(books);
  }
}

Book _book(String id, {String? series, double? volume, String? publisher}) {
  return Book(
    id: id,
    title: id,
    author: '',
    publisher: publisher,
    status: ReadingStatus.tsundoku,
    createdAt: DateTime(2026),
    seriesTitle: series,
    volumeNumber: volume,
  );
}

Future<_FakeBooksNotifier> _pump(WidgetTester tester, List<Book> books) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final notifier = _FakeBooksNotifier(books);
  final id = books.first.id;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        booksProvider.overrideWith(() => notifier),
        bookMemosProvider(id).overrideWith((ref) async => []),
        readingHistoriesProvider(id).overrideWith((ref) async => []),
        purchaseInfosProvider(id).overrideWith((ref) async => []),
      ],
      child: MaterialApp(home: BookDetailScreen(bookId: id)),
    ),
  );
  await tester.pumpAndSettle();
  return notifier;
}

Finder _row(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(Row));

void main() {
  testWidgets('シリーズ名・巻数を表示し、同じシリーズが2冊以上ならシリーズの画面に進める', (
    WidgetTester tester,
  ) async {
    await _pump(tester, [
      _book('ワンピ3', series: 'ONE PIECE', volume: 3),
      _book('ワンピ1', series: 'one piece', volume: 1),
    ]);

    expect(
      find.descendant(of: _row('シリーズ名'), matching: find.text('ONE PIECE')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _row('巻数'), matching: find.text('3巻')),
      findsOneWidget,
    );

    await tester.tap(find.text('シリーズの本を見る（2冊）'));
    await tester.pumpAndSettle();
    expect(find.byType(SeriesScreen), findsOneWidget);
  });

  testWidgets('シリーズの本が1冊だけならシリーズの画面へのボタンは出さない', (WidgetTester tester) async {
    await _pump(tester, [_book('単巻', series: 'X', volume: 1), _book('別の本')]);

    expect(find.textContaining('シリーズの本を見る'), findsNothing);
  });

  testWidgets('出版社を表示し、鉛筆ボタンから変えられる（空にすると未設定）', (WidgetTester tester) async {
    final notifier = await _pump(tester, [_book('本', publisher: '岩波書店')]);
    expect(
      find.descendant(of: _row('出版社'), matching: find.text('岩波書店')),
      findsOneWidget,
    );

    Future<void> edit(String text) async {
      await tester.tap(
        find.descendant(of: _row('出版社'), matching: find.byIcon(Icons.edit)),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), text);
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
    }

    await edit('新潮社');
    expect(notifier.books.single.publisher, '新潮社');
    await edit('');
    expect(notifier.books.single.publisher, isNull);
    expect(
      find.descendant(of: _row('出版社'), matching: find.text('未設定')),
      findsOneWidget,
    );
  });

  testWidgets('鉛筆ボタンからシリーズ名・巻数を変えられる（空にすると未設定）', (WidgetTester tester) async {
    final notifier = await _pump(tester, [_book('本', series: '旧シリーズ')]);

    await tester.tap(
      find.descendant(of: _row('シリーズ名'), matching: find.byIcon(Icons.edit)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(notifier.books.single.seriesTitle, isNull);

    await tester.tap(
      find.descendant(of: _row('巻数'), matching: find.byIcon(Icons.edit)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '１．５');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(notifier.books.single.volumeNumber, 1.5);
    expect(find.text('1.5巻'), findsOneWidget);
  });
}
