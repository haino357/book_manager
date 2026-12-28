import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/purchase_info.dart';
import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/clock_provider.dart';
import 'package:book_manager/providers/package_info_provider.dart';
import 'package:book_manager/providers/purchase_info_provider.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/screens/book_detail_screen.dart';
import 'package:book_manager/screens/main_screen.dart';
import 'package:book_manager/screens/settings_screen.dart';
import 'package:book_manager/screens/statistics_screen.dart';
import 'package:book_manager/utils/reading_activity.dart';
import 'package:book_manager/widgets/book_card.dart';
import 'package:book_manager/widgets/reading_calendar.dart';
import 'package:book_manager/widgets/shelf_items.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _phone = Size(390, 844);
const _tabletPortrait = Size(744, 1133);
const _tabletLandscape = Size(1376, 1032);

class _FakeBooksNotifier extends BooksNotifier {
  _FakeBooksNotifier(this._books);
  List<Book> _books;

  @override
  Future<List<Book>> build() async => _books;

  @override
  Future<void> deleteBook(String id) async {
    _books = [
      for (final book in _books)
        if (book.id != id) book,
    ];
    state = AsyncData(_books);
  }
}

class _FakeMonthlyLogs extends ReadingLogNotifier {
  @override
  Future<List<ReadingLog>> build(DateTime arg) async => [];
}

final _books = [
  for (var i = 1; i <= 8; i++)
    Book(
      id: 'b$i',
      title: '本$i',
      author: '著者$i',
      status: ReadingStatus.tsundoku,
      createdAt: DateTime(2026, 1, i),
    ),
];

void _resize(WidgetTester tester, Size size) {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
}

Future<void> _pump(
  WidgetTester tester,
  Size size, {
  String layout = 'largeGrid',
  List<Book>? books,
}) async {
  _resize(tester, size);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'shelf_layout': layout});
  final preferences = await SharedPreferences.getInstance();
  final shelf = books ?? _books;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        booksProvider.overrideWith(() => _FakeBooksNotifier(shelf)),
        allPurchaseInfosProvider.overrideWith(
          (ref) async => <String, List<PurchaseInfo>>{},
        ),
        monthlyReadingLogsProvider.overrideWith(_FakeMonthlyLogs.new),
        readingStreakProvider.overrideWith((ref) async => 0),
        readingActivityProvider.overrideWith((ref) async {
          final today = ref.watch(todayProvider);
          return ReadingActivity.of([
            ReadingLog(id: 1, date: today, createdAt: today, pages: 30),
          ], today: today);
        }),
        packageInfoProvider.overrideWith(
          (ref) async => PackageInfo(
            appName: 'Tsundoku',
            packageName: 'com.example.book_manager',
            version: '1.0.0',
            buildNumber: '1',
          ),
        ),
        for (final book in shelf) ...[
          bookMemosProvider(book.id).overrideWith((ref) async => []),
          readingHistoriesProvider(book.id).overrideWith((ref) async => []),
          purchaseInfosProvider(book.id).overrideWith((ref) async => []),
        ],
      ],
      child: const MaterialApp(home: MainScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

/// 1行目に並んでいる数
int _columns<T extends Widget>(WidgetTester tester) {
  final tops = [
    for (final element in find.byType(T).evaluate())
      tester.getTopLeft(find.byWidget(element.widget)).dy,
  ];
  return tops.where((top) => (top - tops.first).abs() < 1).length;
}

void main() {
  group('ナビゲーション', () {
    testWidgets('狭い画面では下、広い画面では左の列に出す', (WidgetTester tester) async {
      await _pump(tester, _phone);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);

      _resize(tester, _tabletPortrait);
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsOneWidget);

      await tester.tap(find.text('設定'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, '設定'), findsOneWidget);
    });

    testWidgets('広さが変わっても、検索文字と選んでいるタブを保つ', (WidgetTester tester) async {
      await _pump(tester, _phone);
      await tester.enterText(find.byType(TextField), '本3');
      await tester.pumpAndSettle();
      expect(find.byType(BookCard), findsOneWidget);

      for (final size in [_tabletLandscape, _tabletPortrait, _phone]) {
        _resize(tester, size);
        await tester.pumpAndSettle();
        expect(find.widgetWithText(TextField, '本3'), findsOneWidget);
        expect(find.byType(BookCard), findsOneWidget);
      }

      await tester.tap(find.text('統計'));
      await tester.pumpAndSettle();
      _resize(tester, _tabletLandscape);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, '統計'), findsOneWidget);
    });
  });

  testWidgets('統計のタイルから、カレンダーのその日へ移れる', (WidgetTester tester) async {
    await _pump(tester, _tabletLandscape);
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day - 70);

    Future<void> openFromTile() async {
      await tester.tap(find.text('統計'));
      await tester.pumpAndSettle();
      // 10週前の同じ曜日のタイル
      final rect = tester.getRect(
        find.byKey(const ValueKey('reading_activity_tiles')),
      );
      final pitch = rect.height / 7;
      await tester.tapAt(
        Offset(
          rect.right - pitch * 10.5,
          rect.top + pitch * (day.weekday - 0.5),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('カレンダーで見る'));
      await tester.pumpAndSettle();
    }

    await openFromTile();
    expect(find.widgetWithText(AppBar, '読書カレンダー'), findsOneWidget);
    expect(find.text('${day.month}/${day.day}の記録'), findsOneWidget);
    expect(find.text('${day.year}年${day.month}月'), findsOneWidget);

    // カレンダーで月を変えたあと、同じ日をもう一度押しても移れる
    await tester.tap(find.byTooltip('前の月'));
    await tester.pumpAndSettle();
    expect(find.text('${day.year}年${day.month}月'), findsNothing);
    await openFromTile();
    expect(find.text('${day.year}年${day.month}月'), findsOneWidget);
  });

  group('本棚の列の数', () {
    testWidgets('「大きく」はスマホの幅では2列のまま、広いと増える', (WidgetTester tester) async {
      await _pump(tester, _phone);
      for (final width in [320.0, 375.0, 402.0, 440.0]) {
        _resize(tester, Size(width, 900));
        await tester.pumpAndSettle();
        expect(_columns<BookCard>(tester), 2, reason: '幅 $width');
      }
      _resize(tester, _tabletPortrait);
      await tester.pumpAndSettle();
      expect(_columns<BookCard>(tester), greaterThan(2));
    });

    testWidgets('「大きく」は、カードが細くなる幅でも中身がはみ出さない', (WidgetTester tester) async {
      final books = [
        for (var i = 1; i <= 8; i++)
          Book(
            id: 'b$i',
            title: '2行に折り返すとても長い題名の本 その$i',
            author: '著者$i',
            status: ReadingStatus.values[i % 4],
            createdAt: DateTime(2026, 1, i),
          ),
      ];
      await _pump(tester, _phone, books: books);
      // はみ出すと、描くときの例外でテストが失敗する
      for (final width in [320.0, 375.0, 507.0, 600.0, 744.0, 921.0, 1133.0]) {
        _resize(tester, Size(width, 900));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '幅 $width');
        expect(find.byType(BookCard), findsWidgets);
      }
    });

    testWidgets('「リスト」はスマホでは1列、広いと2列にし、全ての本を出す', (WidgetTester tester) async {
      await _pump(tester, _phone, layout: 'list');
      expect(_columns<BookListTile>(tester), 1);

      _resize(tester, const Size(820, 1600));
      await tester.pumpAndSettle();
      expect(_columns<BookListTile>(tester), 2);
      expect(find.byType(BookListTile), findsNWidgets(_books.length));
    });
  });

  testWidgets('絞り込みのチップは、広くて全て収まるときも左にそろえる', (WidgetTester tester) async {
    await _pump(tester, _tabletLandscape);
    expect(
      tester.getTopLeft(find.widgetWithText(FilterChip, 'お気に入り')).dx,
      closeTo(tester.getTopLeft(find.byType(TextField)).dx, 1),
    );
  });

  group('本棚と詳細を並べる', () {
    testWidgets('広い画面では、選んだ本の詳細を右に出し、選び直せる', (WidgetTester tester) async {
      await _pump(tester, _tabletLandscape);
      expect(find.text('本を選ぶと、ここに詳細が出ます'), findsOneWidget);

      await tester.tap(find.widgetWithText(BookCard, '本8'));
      await tester.pumpAndSettle();
      expect(find.byType(BookCard), findsWidgets);
      expect(
        tester.widget<BookDetailScreen>(find.byType(BookDetailScreen)).bookId,
        'b8',
      );
      // 画面を開いたのではないので、戻るボタンは出さない
      expect(find.byType(BackButton), findsNothing);

      await tester.tap(find.widgetWithText(BookCard, '本7'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<BookDetailScreen>(find.byType(BookDetailScreen)).bookId,
        'b7',
      );
    });

    testWidgets('並べて出している本を削除しても本棚は閉じず、右は選んでいない表示に戻る', (
      WidgetTester tester,
    ) async {
      await _pump(tester, _tabletLandscape);
      await tester.tap(find.widgetWithText(BookCard, '本8'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(BookDetailScreen),
          matching: find.byType(PopupMenuButton<String>),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('削除'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '削除'));
      await tester.pumpAndSettle();

      expect(find.byType(MainScreen), findsOneWidget);
      expect(find.widgetWithText(BookCard, '本8'), findsNothing);
      expect(find.widgetWithText(BookCard, '本7'), findsOneWidget);
      expect(find.text('本を選ぶと、ここに詳細が出ます'), findsOneWidget);
      expect(find.text('本を削除しました'), findsOneWidget);
    });

    testWidgets('並べられない広さでは、詳細の画面を開く', (WidgetTester tester) async {
      await _pump(tester, _tabletPortrait);
      expect(find.text('本を選ぶと、ここに詳細が出ます'), findsNothing);

      await tester.tap(find.widgetWithText(BookCard, '本8'));
      await tester.pumpAndSettle();
      expect(find.byType(BookDetailScreen), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);
    });
  });

  testWidgets('統計とカレンダーは、広い画面では左右に分ける', (WidgetTester tester) async {
    await _pump(tester, _tabletLandscape);
    await tester.tap(find.text('統計'));
    await tester.pumpAndSettle();
    final cards = find.descendant(
      of: find.byType(StatisticsScreen),
      matching: find.byType(Card),
    );
    // 1年分のタイルは横いっぱいに出し、その下を左右に分ける
    final activity = tester.getRect(cards.at(0));
    final others = [for (var i = 1; i < 7; i++) tester.getRect(cards.at(i))];
    expect({for (final card in others) card.left}, hasLength(2));
    for (final card in others) {
      expect(card.top, greaterThan(activity.bottom));
      expect(card.width, lessThan(activity.width / 2));
    }

    await tester.tap(find.text('カレンダー'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('連続読書')).dx,
      greaterThan(tester.getTopRight(find.byType(ReadingCalendar)).dx),
    );
  });

  testWidgets('記録する本を選ぶシートは、スマホの幅では3列、広いと増える', (WidgetTester tester) async {
    Future<int> columns(Size size) async {
      await _pump(tester, size);
      await tester.tap(find.text('カレンダー'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('記録する'));
      await tester.pumpAndSettle();
      final grid = tester.renderObject<RenderSliverGrid>(
        find.byType(SliverGrid),
      );
      final layout = grid.gridDelegate.getLayout(grid.constraints);
      final first = layout.getGeometryForChildIndex(0);
      var count = 1;
      while (layout.getGeometryForChildIndex(count).scrollOffset ==
          first.scrollOffset) {
        count++;
      }
      await tester.pumpWidget(const SizedBox());
      return count;
    }

    expect(await columns(const Size(320, 800)), 3);
    expect(await columns(const Size(440, 900)), 3);
    expect(await columns(_tabletLandscape), greaterThan(3));
  });

  testWidgets('設定の中身は、広い画面でも横に広がりすぎない', (WidgetTester tester) async {
    await _pump(tester, _tabletLandscape);
    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();
    final tile = find.descendant(
      of: find.byType(SettingsScreen),
      matching: find.widgetWithText(ListTile, 'タグの管理'),
    );
    expect(tester.getSize(tile).width, 640);
  });
}
