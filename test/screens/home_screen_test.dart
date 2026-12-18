import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/screens/home_screen.dart';
import 'package:book_manager/widgets/book_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeBooksNotifier extends BooksNotifier {
  _FakeBooksNotifier(List<Book> books) : _books = [...books];
  final List<Book> _books;

  @override
  Future<List<Book>> build() async => _books;

  /// DBに触れず、メモリ上で切り替える
  @override
  Future<void> toggleFavorite(Book book) async {
    final index = _books.indexWhere((b) => b.id == book.id);
    _books[index] = book.copyWith(isFavorite: !book.isFavorite);
    state = AsyncData([..._books]);
  }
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
    overrides: [
      sharedPreferencesProvider.overrideWithValue(_preferences),
      booksProvider.overrideWith(() => _FakeBooksNotifier(books)),
    ],
    child: const MaterialApp(home: HomeScreen()),
  );
}

final _books = [
  _book('未購入1', ReadingStatus.wishlist, price: 1500),
  _book('積読1', ReadingStatus.tsundoku, price: 1980),
  _book('積読2', ReadingStatus.tsundoku, price: 880),
  _book('積読3', ReadingStatus.tsundoku),
  _book('読書中1', ReadingStatus.reading, price: 2200),
  _book('読了1', ReadingStatus.completed, price: 5000),
  _book('読了2', ReadingStatus.completed, price: 1000),
];

late SharedPreferences _preferences;

void main() {
  // 並び順の保存がテストの間で残らないよう、毎回空にする
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    _preferences = await SharedPreferences.getInstance();
  });
  testWidgets('全て表示中はサマリーを出さない', (WidgetTester tester) async {
    await tester.pumpWidget(_buildApp(_books));
    await tester.pumpAndSettle();

    expect(find.byType(StatusPriceSummary), findsNothing);
  });

  for (final (status, expected) in [
    (ReadingStatus.wishlist, '未購入: 1冊 / 合計 ¥1,500'),
    (ReadingStatus.tsundoku, '積読: 3冊 / 合計 ¥2,860'),
    (ReadingStatus.reading, '読書中: 1冊 / 合計 ¥2,200'),
    (ReadingStatus.completed, '読了: 2冊 / 合計 ¥6,000'),
  ]) {
    testWidgets('${status.displayName}で絞り込むとその冊数と合計金額を表示する', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildApp(_books));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilterChip, status.displayName));
      await tester.pumpAndSettle();

      expect(find.text(expected), findsOneWidget);
    });
  }

  testWidgets('価格未入力の本は合計から除き、その冊数を注記する', (WidgetTester tester) async {
    await tester.pumpWidget(_buildApp(_books));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilterChip, '積読'));
    await tester.pumpAndSettle();
    expect(find.text('価格未入力の1冊は合計に含みません'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterChip, '読了'));
    await tester.pumpAndSettle();
    expect(find.textContaining('価格未入力'), findsNothing);
  });

  testWidgets('カードのハートでお気に入りにし、お気に入りで絞り込める', (WidgetTester tester) async {
    await tester.pumpWidget(
      _buildApp([
        _book('こころ', ReadingStatus.reading),
        _book('坊っちゃん', ReadingStatus.completed),
      ]),
    );
    await tester.pumpAndSettle();

    // こころのカードのハートを押す
    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: find.text('こころ'),
          matching: find.byType(BookCard),
        ),
        matching: find.byTooltip('お気に入りに追加'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilterChip, 'お気に入り'));
    await tester.pumpAndSettle();

    expect(find.text('こころ'), findsOneWidget);
    expect(find.text('坊っちゃん'), findsNothing);
  });

  testWidgets('お気に入りが無いときは該当なしの表示にする', (WidgetTester tester) async {
    await tester.pumpWidget(_buildApp([_book('こころ', ReadingStatus.reading)]));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilterChip, 'お気に入り'));
    await tester.pumpAndSettle();

    expect(find.byType(BookCard), findsNothing);
    expect(find.text('本がまだありません'), findsNothing);
    expect(find.text('該当する本が見つかりません'), findsOneWidget);
  });

  group('並び替え', () {
    final books = [
      Book(
        id: '1',
        title: 'いちご',
        author: '',
        status: ReadingStatus.tsundoku,
        createdAt: DateTime(2026),
      ),
      Book(
        id: '2',
        title: 'アップル',
        author: '',
        status: ReadingStatus.tsundoku,
        createdAt: DateTime(2026, 3),
      ),
      Book(
        id: '3',
        title: 'ぶどう',
        author: '',
        status: ReadingStatus.tsundoku,
        createdAt: DateTime(2026, 2),
      ),
    ];

    // 一覧は見えているカードだけを作るため、全てのカードが入る高さにする
    void useTallSurface(WidgetTester tester) {
      tester.view
        ..physicalSize = const Size(800, 1600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    List<String> cardTitles(WidgetTester tester) => tester
        .widgetList<BookCard>(find.byType(BookCard))
        .map((card) => card.book.title)
        .toList();

    testWidgets('最初は登録日の新しい順で、メニューからタイトル順・向きを選べる', (WidgetTester tester) async {
      useTallSurface(tester);
      await tester.pumpWidget(_buildApp(books));
      await tester.pumpAndSettle();
      expect(cardTitles(tester), ['アップル', 'ぶどう', 'いちご']);
      expect(find.byTooltip('並び替え（登録日・新しい順）'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.sort));
      await tester.pumpAndSettle();
      for (final label in ['登録日', 'タイトル', '著者', '評価', '読了日', '新しい順', '古い順']) {
        expect(find.text(label), findsOneWidget);
      }
      await tester.tap(find.text('タイトル'));
      await tester.pumpAndSettle();

      // カタカナもひらがなと同じ五十音順に並ぶ
      expect(cardTitles(tester), ['アップル', 'いちご', 'ぶどう']);
      expect(find.byTooltip('並び替え（タイトル・昇順（A→Z・あ→ん））'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.sort));
      await tester.pumpAndSettle();
      await tester.tap(find.text('降順（Z→A・ん→あ）'));
      await tester.pumpAndSettle();

      expect(cardTitles(tester), ['ぶどう', 'いちご', 'アップル']);
      expect(_preferences.getString('book_sort_field'), 'title');
      expect(_preferences.getBool('book_sort_ascending'), isFalse);
    });

    testWidgets('保存した並び順で開く', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'book_sort_field': 'createdAt',
        'book_sort_ascending': true,
      });
      _preferences = await SharedPreferences.getInstance();

      useTallSurface(tester);
      await tester.pumpWidget(_buildApp(books));
      await tester.pumpAndSettle();

      expect(cardTitles(tester), ['いちご', 'ぶどう', 'アップル']);
      expect(find.byTooltip('並び替え（登録日・古い順）'), findsOneWidget);
    });
  });
}
