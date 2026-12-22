import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/purchase_info.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/purchase_info_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/screens/home_screen.dart';
import 'package:book_manager/screens/series_screen.dart';
import 'package:book_manager/widgets/book_card.dart';
import 'package:book_manager/widgets/next_to_read.dart';
import 'package:book_manager/widgets/shelf_items.dart';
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

Widget _buildApp(
  List<Book> books, {
  Map<String, List<PurchaseInfo>> purchases = const {},
}) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(_preferences),
      booksProvider.overrideWith(() => _FakeBooksNotifier(books)),
      allPurchaseInfosProvider.overrideWith((ref) async => purchases),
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

  group('次に読む', () {
    testWidgets('絞り込んでいないときは本の上に「次に読む」の列を出し、絞り込むと隠す', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _buildApp([
          ..._books,
          Book(
            id: '次の本',
            title: '次の本',
            author: '',
            status: ReadingStatus.tsundoku,
            createdAt: DateTime(2026),
            nextOrder: 1,
          ),
        ]),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NextToReadShelf), findsOneWidget);
      expect(find.byTooltip('次の本'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, '読了'));
      await tester.pumpAndSettle();
      expect(find.byType(NextToReadShelf), findsNothing);
    });
  });

  group('積読のまとめ', () {
    testWidgets('本棚の上に積読の冊数・金額を出し、タップで積読に絞り込む', (WidgetTester tester) async {
      await tester.pumpWidget(
        _buildApp(
          _books,
          // 支払額があれば定価より優先する（1980 → 1500）
          purchases: {
            '積読1': [
              const PurchaseInfo(
                id: 1,
                bookId: '積読1',
                format: BookFormat.paper,
                price: 1500,
              ),
            ],
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('積読 3冊・¥2,380・金額不明 1冊'), findsOneWidget);

      await tester.tap(find.text('積読 3冊・¥2,380・金額不明 1冊'));
      await tester.pumpAndSettle();

      // 積読に絞り込むと、まとめは絞り込みのサマリーに代わる
      expect(find.byType(TsundokuSummaryBar), findsNothing);
      expect(find.text('積読: 3冊 / 合計 ¥2,380'), findsOneWidget);
      expect(find.text('金額の分からない1冊は合計に含みません'), findsOneWidget);
      expect(find.text('読了1'), findsNothing);
    });

    testWidgets('積読が無ければ出さない', (WidgetTester tester) async {
      await tester.pumpWidget(
        _buildApp([_book('読了1', ReadingStatus.completed, price: 1000)]),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TsundokuSummaryBar), findsOneWidget);
      expect(find.textContaining('積読 '), findsNothing);
    });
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
    expect(find.text('金額の分からない1冊は合計に含みません'), findsOneWidget);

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
        updatedAt: DateTime(2026, 5),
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

    testWidgets('最初は更新日の新しい順で、メニューからタイトル順・向きを選べる', (WidgetTester tester) async {
      useTallSurface(tester);
      await tester.pumpWidget(_buildApp(books));
      await tester.pumpAndSettle();
      // いちごは登録がいちばん古いが、更新がいちばん新しい
      expect(cardTitles(tester), ['いちご', 'アップル', 'ぶどう']);
      expect(find.byTooltip('並び替え（更新日・新しい順）'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.sort));
      await tester.pumpAndSettle();
      for (final label in [
        '登録日',
        'タイトル',
        '著者',
        '出版社',
        '評価',
        '読了日',
        '更新日',
        '新しい順',
        '古い順',
      ]) {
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

    testWidgets('登録日を選ぶと登録日の新しい順、更新日に戻すと最近更新した本から並ぶ', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      await tester.pumpWidget(_buildApp(books));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.sort));
      await tester.pumpAndSettle();
      await tester.tap(find.text('登録日'));
      await tester.pumpAndSettle();
      expect(cardTitles(tester), ['アップル', 'ぶどう', 'いちご']);
      expect(find.byTooltip('並び替え（登録日・新しい順）'), findsOneWidget);
      expect(_preferences.getString('book_sort_field'), 'createdAt');

      await tester.tap(find.byIcon(Icons.sort));
      await tester.pumpAndSettle();
      await tester.tap(find.text('更新日'));
      await tester.pumpAndSettle();
      expect(cardTitles(tester), ['いちご', 'アップル', 'ぶどう']);
      expect(_preferences.getString('book_sort_field'), 'updatedAt');
    });

    testWidgets('出版社を選ぶと出版社の順になり、出版社の無い本は最後', (WidgetTester tester) async {
      useTallSurface(tester);
      await tester.pumpWidget(
        _buildApp([
          books[0],
          books[1].copyWith(publisher: 'しんちょうしゃ'),
          books[2].copyWith(publisher: 'いわなみしょてん'),
        ]),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.sort));
      await tester.pumpAndSettle();
      await tester.tap(find.text('出版社'));
      await tester.pumpAndSettle();

      expect(cardTitles(tester), ['ぶどう', 'アップル', 'いちご']);
      expect(find.byTooltip('並び替え（出版社・昇順（A→Z・あ→ん））'), findsOneWidget);
      expect(_preferences.getString('book_sort_field'), 'publisher');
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

  group('本棚の表示とシリーズ', () {
    Book seriesBook(
      String id, {
      required String series,
      double? volume,
      ReadingStatus status = ReadingStatus.tsundoku,
    }) {
      return Book(
        id: id,
        title: id,
        author: '作者',
        status: status,
        createdAt: DateTime(2026),
        seriesTitle: series,
        volumeNumber: volume,
      );
    }

    final books = [
      _book('こころ', ReadingStatus.reading),
      seriesBook(
        'ワンピ1',
        series: 'ONE PIECE',
        volume: 1,
        status: ReadingStatus.completed,
      ),
      seriesBook(
        'ワンピ2',
        series: 'ONE PIECE',
        volume: 2,
        status: ReadingStatus.completed,
      ),
      seriesBook('ワンピ3', series: 'ONE PIECE', volume: 3),
    ];

    void useTallSurface(WidgetTester tester) {
      tester.view
        ..physicalSize = const Size(800, 1600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    Future<void> chooseFromMenu(WidgetTester tester, String label) async {
      await tester.tap(find.byTooltip('本棚の表示'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    testWidgets('同じシリーズの本は1枚にまとめ、冊数と読んだところを出す', (WidgetTester tester) async {
      useTallSurface(tester);
      await tester.pumpWidget(_buildApp(books));
      await tester.pumpAndSettle();

      expect(find.byType(BookCard), findsOneWidget);
      expect(find.byType(SeriesCard), findsOneWidget);
      expect(find.text('ワンピ1'), findsNothing);
      expect(find.bySemanticsLabel('シリーズ「ONE PIECE」3冊'), findsOneWidget);
      final card = tester.widget<SeriesCard>(find.byType(SeriesCard));
      expect(seriesProgressText(card.series), '2巻まで読了');
    });

    testWidgets('シリーズを押すとシリーズの画面で巻数順に一覧し、各巻の詳細に進める', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      await tester.pumpWidget(_buildApp(books));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(SeriesCard));
      await tester.pumpAndSettle();

      expect(find.byType(SeriesScreen), findsOneWidget);
      expect(find.text('ONE PIECE'), findsWidgets);
      expect(find.text('3冊・2巻まで読了'), findsOneWidget);
      final titles = tester
          .widgetList<BookListTile>(find.byType(BookListTile))
          .map((tile) => tile.book.id)
          .toList();
      expect(titles, ['ワンピ1', 'ワンピ2', 'ワンピ3']);
      expect(find.text('1巻  ワンピ1'), findsOneWidget);
    });

    testWidgets('メニューでシリーズのまとめを外すと1冊ずつ並べ、設定を保存する', (WidgetTester tester) async {
      useTallSurface(tester);
      await tester.pumpWidget(_buildApp(books));
      await tester.pumpAndSettle();

      await chooseFromMenu(tester, 'シリーズをまとめて表示');

      expect(find.byType(SeriesCard), findsNothing);
      expect(find.byType(BookCard), findsNWidgets(4));
      expect(_preferences.getBool('shelf_group_series'), isFalse);
    });

    testWidgets('メニューで「小さく」「リスト」に切り替え、設定を保存する', (WidgetTester tester) async {
      useTallSurface(tester);
      await tester.pumpWidget(_buildApp(books));
      await tester.pumpAndSettle();

      await chooseFromMenu(tester, '小さく');
      expect(find.byType(CompactBookCard), findsOneWidget);
      expect(find.byType(CompactSeriesCard), findsOneWidget);
      expect(find.byType(BookCard), findsNothing);
      expect(_preferences.getString('shelf_layout'), 'smallGrid');

      await chooseFromMenu(tester, 'リスト');
      expect(find.byType(BookListTile), findsOneWidget);
      expect(find.byType(SeriesListTile), findsOneWidget);
      expect(_preferences.getString('shelf_layout'), 'list');

      // リストでもハートでお気に入りにできる
      await tester.tap(find.byTooltip('お気に入りに追加'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('お気に入りから外す'), findsOneWidget);
    });

    testWidgets('保存した表示方法で開く', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'shelf_layout': 'list'});
      _preferences = await SharedPreferences.getInstance();
      useTallSurface(tester);
      await tester.pumpWidget(_buildApp(books));
      await tester.pumpAndSettle();

      expect(find.byType(BookListTile), findsOneWidget);
      expect(find.byType(BookCard), findsNothing);
    });

    testWidgets('ステータスで絞り込むと、合う巻のあるシリーズだけを出す', (WidgetTester tester) async {
      useTallSurface(tester);
      await tester.pumpWidget(_buildApp(books));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilterChip, '積読'));
      await tester.pumpAndSettle();
      expect(find.byType(SeriesCard), findsOneWidget);
      expect(find.byType(BookCard), findsNothing);

      await tester.tap(find.widgetWithText(FilterChip, '読書中'));
      await tester.pumpAndSettle();
      expect(find.byType(SeriesCard), findsNothing);
      expect(find.byType(BookCard), findsOneWidget);
    });

    testWidgets('シリーズ名でも検索できる', (WidgetTester tester) async {
      useTallSurface(tester);
      await tester.pumpWidget(_buildApp(books));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'one piece');
      await tester.pumpAndSettle();

      expect(find.byType(SeriesCard), findsOneWidget);
      expect(find.text('こころ'), findsNothing);
    });
  });
}
