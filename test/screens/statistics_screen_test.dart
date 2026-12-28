import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/purchase_info.dart';
import 'package:book_manager/models/reading_history.dart';
import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/purchase_info_provider.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/providers/statistics_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/repositories/reading_history_repository.dart';
import 'package:book_manager/screens/book_detail_screen.dart';
import 'package:book_manager/screens/statistics_screen.dart';
import 'package:book_manager/utils/reading_activity.dart';
import 'package:book_manager/widgets/book_cover_image.dart';
import 'package:book_manager/widgets/reading_activity_card.dart';
import 'package:book_manager/widgets/reading_books_row.dart';
import 'package:book_manager/widgets/reading_goal_card.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

late SharedPreferences _preferences;

class _FakeBooksNotifier extends BooksNotifier {
  _FakeBooksNotifier(this._books);
  final List<Book> _books;

  @override
  Future<List<Book>> build() async => _books;
}

class _FakeReadingHistoryRepository extends ReadingHistoryRepository {
  _FakeReadingHistoryRepository(this._histories);
  final List<ReadingHistory> _histories;

  @override
  Future<List<ReadingHistory>> getAllHistories() async => _histories;
}

Widget _buildApp({
  required List<Book> books,
  List<ReadingHistory> histories = const [],
  Map<String, List<PurchaseInfo>> purchases = const {},
  List<ReadingLog> logs = const [],
  DateTime? now,
}) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(_preferences),
      booksProvider.overrideWith(() => _FakeBooksNotifier(books)),
      allPurchaseInfosProvider.overrideWith((ref) async => purchases),
      readingActivityProvider.overrideWith(
        (ref) async =>
            ReadingActivity.of(logs, today: now ?? DateTime(2026, 12, 28)),
      ),
      if (now != null) statisticsClockProvider.overrideWithValue(() => now),
      readingHistoryRepositoryProvider.overrideWithValue(
        _FakeReadingHistoryRepository(histories),
      ),
    ],
    child: const MaterialApp(home: StatisticsScreen()),
  );
}

Book _book(
  String id,
  ReadingStatus status, {
  DateTime? createdAt,
  DateTime? completedAt,
  DateTime? startedAt,
  int? totalPages,
  int? currentPage,
  int? price,
  DateTime? updatedAt,
}) {
  return Book(
    id: id,
    title: id,
    author: '',
    status: status,
    createdAt: createdAt ?? DateTime(2026),
    completedAt: completedAt,
    startedAt: startedAt,
    totalPages: totalPages,
    currentPage: currentPage,
    price: price,
    updatedAt: updatedAt,
  );
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    _preferences = await SharedPreferences.getInstance();
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.views.first.physicalSize = const Size(800, 2000);
    binding.platformDispatcher.views.first.devicePixelRatio = 1;
  });

  tearDown(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.views.first.resetPhysicalSize();
    binding.platformDispatcher.views.first.resetDevicePixelRatio();
  });

  testWidgets('本がなければ空の状態を表示する', (WidgetTester tester) async {
    await tester.pumpWidget(_buildApp(books: []));
    await tester.pumpAndSettle();

    expect(find.text('本を登録すると統計が表示されます'), findsOneWidget);
    expect(find.byType(PieChart), findsNothing);
    expect(find.byType(BarChart), findsNothing);
  });

  group('読書アクティビティ', () {
    final today = DateTime(2026, 12, 28); // 月曜
    final books = [_book('a', ReadingStatus.reading)];
    ReadingLog log(int id, DateTime date, {int? pages}) =>
        ReadingLog(id: id, date: date, createdAt: date, pages: pages);
    final logs = [log(1, today, pages: 1230), log(2, DateTime(2026, 12, 21))];
    final tiles = find.byKey(const ValueKey('reading_activity_tiles'));

    /// 今週から [weeksAgo] 週前の、月曜のタイルを押す
    Future<void> tapMonday(WidgetTester tester, int weeksAgo) async {
      final rect = tester.getRect(tiles);
      final pitch = rect.height / 7;
      await tester.tapAt(
        Offset(rect.right - pitch * (weeksAgo + 0.5), rect.top + pitch / 2),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('1年の日数とページ数をまとめ、押したタイルの日の中身を出す', (WidgetTester tester) async {
      await tester.pumpWidget(_buildApp(books: books, logs: logs, now: today));
      await tester.pumpAndSettle();

      expect(find.text('この1年で2日・1,230ページ'), findsOneWidget);
      expect(find.text('タイルを押すと、その日に読んだページ数が出ます'), findsOneWidget);
      expect(find.text('カレンダーで見る'), findsNothing);

      await tapMonday(tester, 0);
      expect(find.text('2026年12月28日（月）'), findsOneWidget);
      expect(find.text('1,230ページ'), findsOneWidget);
      expect(find.text('カレンダーで見る'), findsOneWidget);

      await tapMonday(tester, 1);
      expect(find.text('2026年12月21日（月）'), findsOneWidget);
      expect(find.text('記録あり（ページ数なし）'), findsOneWidget);

      await tapMonday(tester, 2);
      expect(find.text('2026年12月14日（月）'), findsOneWidget);
      // 凡例と、押した日の中身
      expect(find.text('記録なし'), findsNWidgets(2));
    });

    testWidgets('ページ数がまだ無ければ、日数だけを出す', (WidgetTester tester) async {
      await tester.pumpWidget(
        _buildApp(books: books, logs: [logs.last], now: today),
      );
      await tester.pumpAndSettle();
      expect(find.text('この1年で1日'), findsOneWidget);
    });

    testWidgets('スマホでは横にスクロールして今週から見せ、広いと1年分を収める', (WidgetTester tester) async {
      final view = tester.view..physicalSize = const Size(390, 2000);
      await tester.pumpWidget(_buildApp(books: books, logs: logs, now: today));
      await tester.pumpAndSettle();
      expect(tester.getRect(tiles).left, lessThan(0));
      expect(tester.getRect(tiles).right, lessThanOrEqualTo(390));

      for (final width in [840.0, 957.0, 1376.0]) {
        view.physicalSize = Size(width, 2000);
        await tester.pumpAndSettle();
        expect(tester.getRect(tiles).left, greaterThan(0), reason: '幅 $width');
        expect(tester.getRect(tiles).right, lessThan(width));
      }
    });

    testWidgets('文字を大きくしても、はみ出さない', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 2000);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            readingActivityProvider.overrideWith(
              (ref) async => ReadingActivity.of(logs, today: today),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: ReadingActivityCard()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tapMonday(tester, 1);
      expect(find.text('記録あり（ページ数なし）'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('読み上げでは、タイルを1つずつ読まず、まとめを読む', (WidgetTester tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_buildApp(books: books, logs: logs, now: today));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('この1年で2日・1,230ページ')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('20ページ未満')), findsNothing);
      handle.dispose();
    });
  });

  group('読書目標', () {
    final now = DateTime(2026, 7, 2);
    final books = [
      _book('a', ReadingStatus.completed, completedAt: DateTime(2026, 7)),
      _book('b', ReadingStatus.completed, completedAt: DateTime(2026, 2)),
      _book('去年', ReadingStatus.completed, completedAt: DateTime(2025, 12, 31)),
      _book('再読中', ReadingStatus.reading),
    ];
    final histories = [
      ReadingHistory(id: 1, bookId: '再読中', completedAt: DateTime(2026, 3)),
    ];

    testWidgets('目標を決めると進み具合が出て、端末に保存する', (WidgetTester tester) async {
      await tester.pumpWidget(
        _buildApp(books: books, histories: histories, now: now),
      );
      await tester.pumpAndSettle();
      expect(find.text('年間・月間の目標冊数を決めると、ここに進み具合が出ます'), findsOneWidget);

      await tester.tap(find.text('目標を決める'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, '年間の目標'), '50');
      await tester.enterText(find.widgetWithText(TextField, '月間の目標'), '4');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(find.text('2026年'), findsOneWidget);
      expect(find.text('3 / 50冊'), findsOneWidget);
      expect(find.text('あと47冊'), findsOneWidget);
      // 183日で3冊 → 365日で6冊
      expect(find.text('このペースなら年末に6冊'), findsOneWidget);
      // 読了冊数のグラフの「7月」とは別に、カードにも出る
      expect(
        find.descendant(
          of: find.byType(ReadingGoalCard),
          matching: find.text('7月'),
        ),
        findsOneWidget,
      );
      expect(find.text('1 / 4冊'), findsOneWidget);
      expect(_preferences.getInt('reading_goal_yearly'), 50);
      expect(_preferences.getInt('reading_goal_monthly'), 4);
    });

    testWidgets('保存した目標で開き、空・0 にすると目標なしに戻る', (WidgetTester tester) async {
      await _preferences.setInt('reading_goal_yearly', 3);
      await _preferences.setInt('reading_goal_monthly', 4);
      await tester.pumpWidget(
        _buildApp(books: books, histories: histories, now: now),
      );
      await tester.pumpAndSettle();
      expect(find.text('3 / 3冊'), findsOneWidget);
      expect(find.text('目標を達成しました'), findsOneWidget);

      await tester.tap(find.byTooltip('目標を変える'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, '年間の目標'), '');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      // 月間だけでもよい
      expect(find.text('2026年'), findsNothing);
      expect(find.text('1 / 4冊'), findsOneWidget);
      expect(_preferences.containsKey('reading_goal_yearly'), isFalse);

      await tester.tap(find.byTooltip('目標を変える'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, '月間の目標'), '0');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('目標を決める'), findsOneWidget);
    });

    testWidgets('キャンセルしたら目標を変えない', (WidgetTester tester) async {
      await tester.pumpWidget(_buildApp(books: books, now: now));
      await tester.pumpAndSettle();
      await tester.tap(find.text('目標を決める'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, '年間の目標'), '50');
      await tester.tap(find.text('キャンセル'));
      await tester.pumpAndSettle();

      expect(find.text('目標を決める'), findsOneWidget);
      expect(_preferences.containsKey('reading_goal_yearly'), isFalse);
    });

    testWidgets('狭い画面で文字を大きくしても、はみ出さない', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 2000);
      await _preferences.setInt('reading_goal_yearly', 50);
      await _preferences.setInt('reading_goal_monthly', 4);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(_preferences),
            completionDatesProvider.overrideWith((ref) async => [now]),
            statisticsClockProvider.overrideWithValue(() => now),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: ReadingGoalCard()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('1 / 50冊'), findsOneWidget);
    });
  });

  testWidgets('ステータス別の円グラフと月別・年別の読了グラフを表示する', (WidgetTester tester) async {
    final now = DateTime.now();
    final thisMonth = DateTime(now.year, now.month);
    await tester.pumpWidget(
      _buildApp(
        books: [
          _book('a', ReadingStatus.completed, completedAt: thisMonth),
          _book('b', ReadingStatus.reading),
          _book('c', ReadingStatus.wishlist),
          _book('d', ReadingStatus.tsundoku),
        ],
        // b の1回目の読了（再読前）
        histories: [
          ReadingHistory(id: 1, bookId: 'b', completedAt: thisMonth),
          // 5年以上前の読了は月別には含まれない
          ReadingHistory(
            id: 2,
            bookId: 'c',
            completedAt: DateTime(now.year - 6),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    // ステータス別内訳
    expect(find.byType(PieChart), findsOneWidget);
    // 円グラフ中央の合計冊数
    expect(
      find.descendant(
        of: find
            .ancestor(of: find.byType(PieChart), matching: find.byType(Stack))
            .first,
        matching: find.text('4'),
      ),
      findsOneWidget,
    );

    // 積読もステータス別内訳に含まれる
    expect(find.text('積読'), findsOneWidget);

    // 月別（初期表示）
    expect(find.byType(BarChart), findsOneWidget);
    expect(find.text('直近12か月で2冊'), findsOneWidget);

    // 年別に切り替え
    await tester.ensureVisible(find.text('年別'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('年別'));
    await tester.pumpAndSettle();
    expect(find.text('${now.year - 6}〜${now.year}年で3冊'), findsOneWidget);
  });

  group('ステータス別内訳', () {
    // 割合の数字が進み具合と紛れないよう、凡例の行の中だけを見る
    Finder legend(String label, String text) => find.descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(Row)).first,
      matching: find.text(text),
    );

    testWidgets('横棒の代わりに、冊数と割合の凡例を出す', (WidgetTester tester) async {
      await tester.pumpWidget(
        _buildApp(
          books: [
            for (var i = 0; i < 2; i++) _book('w$i', ReadingStatus.wishlist),
            _book('c', ReadingStatus.completed),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(legend('未購入', '2冊'), findsOneWidget);
      expect(legend('未購入', '67%'), findsOneWidget);
      expect(legend('読了', '1冊'), findsOneWidget);
      expect(legend('読了', '33%'), findsOneWidget);
      expect(legend('読書中', '0冊'), findsOneWidget);
      expect(legend('読書中', '0%'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      // 読書中が0冊なら、表紙の列は出さない
      expect(find.byType(ReadingBooksRow), findsNothing);
    });

    testWidgets('読書中の本を、最近更新した順に進み具合と一緒に出す', (WidgetTester tester) async {
      await tester.pumpWidget(
        _buildApp(
          books: [
            _book(
              '古い',
              ReadingStatus.reading,
              totalPages: 200,
              currentPage: 60,
              updatedAt: DateTime(2026, 2),
            ),
            _book(
              '新しい',
              ReadingStatus.reading,
              totalPages: 100,
              currentPage: 61,
              updatedAt: DateTime(2026, 4),
            ),
            // ページ数が無い本は、進み具合を出さず、平均にも入れない
            _book('ページなし', ReadingStatus.reading, updatedAt: DateTime(2026, 3)),
            _book('積んだ本', ReadingStatus.tsundoku),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final row = find.byType(ReadingBooksRow);
      Finder inRow(Finder finder) => find.descendant(of: row, matching: finder);
      expect(inRow(find.byType(BookCoverImage)), findsNWidgets(3));
      expect(inRow(find.text('積んだ本')), findsNothing);
      expect(inRow(find.text('30%')), findsOneWidget);
      expect(inRow(find.text('61%')), findsOneWidget);
      // (30 + 61) / 2 = 45.5 → 46
      expect(find.text('平均 46% まで読んだ'), findsOneWidget);
      double left(String title) => tester.getTopLeft(find.text(title)).dx;
      expect(left('新しい'), lessThan(left('ページなし')));
      expect(left('ページなし'), lessThan(left('古い')));
    });

    testWidgets('ページ数の無い本だけなら、平均を出さない', (WidgetTester tester) async {
      await tester.pumpWidget(
        _buildApp(books: [_book('本', ReadingStatus.reading)]),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ReadingBooksRow), findsOneWidget);
      expect(find.textContaining('まで読んだ'), findsNothing);
    });

    testWidgets('表紙を押すと、その本の詳細を開く', (WidgetTester tester) async {
      await tester.pumpWidget(
        _buildApp(books: [_book('こころ', ReadingStatus.reading)]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BookCoverImage));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(
        tester.widget<BookDetailScreen>(find.byType(BookDetailScreen)).bookId,
        'こころ',
      );
    });

    testWidgets('狭い画面で文字を大きくしても、本が多くてもはみ出さない', (WidgetTester tester) async {
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final books = [
        for (var i = 0; i < 12; i++)
          _book(
            'とても長い題名の本$i',
            ReadingStatus.reading,
            totalPages: 100,
            currentPage: 100,
          ),
      ];
      // はみ出すと、描くときの例外でテストが失敗する
      for (final (width, textScale) in [(320.0, 1.5), (375.0, 2.0)]) {
        tester.view.physicalSize = Size(width, 2000);
        tester.platformDispatcher.textScaleFactorTestValue = textScale;
        await tester.pumpWidget(_buildApp(books: books));
        await tester.pumpAndSettle();
        final row = find.byType(ReadingBooksRow);
        expect(row, findsOneWidget);
        expect(tester.getSize(row).width, lessThan(width));
      }
    });
  });

  group('積読のまとめ', () {
    testWidgets('冊数・金額・いちばん長い積読・平均・期間ごとの冊数・今月の増減を出す', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _buildApp(
          now: DateTime(2026, 12, 20),
          books: [
            _book(
              '三四郎',
              ReadingStatus.tsundoku,
              createdAt: DateTime(2026, 5, 21),
              price: 600,
            ),
            _book(
              'こころ',
              ReadingStatus.tsundoku,
              createdAt: DateTime(2026, 12, 10),
            ),
            _book(
              '坊っちゃん',
              ReadingStatus.reading,
              createdAt: DateTime(2026),
              startedAt: DateTime(2026, 12, 3),
              price: 9999,
            ),
          ],
          purchases: {
            'こころ': [
              PurchaseInfo(
                id: 1,
                bookId: 'こころ',
                format: BookFormat.paper,
                price: 700,
                purchasedAt: DateTime(2026, 11, 30),
              ),
            ],
          },
        ),
      );
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.text('積読のまとめ'));

      expect(find.text('2冊'), findsWidgets);
      expect(find.text('¥1,300'), findsOneWidget);
      expect(find.text('『三四郎』 213日'), findsOneWidget);
      // 平均は (213 + 20) / 2 = 116.5 → 117日
      expect(find.text('117日'), findsOneWidget);
      await _scrollTo(tester, find.text('1年以上'));
      expect(find.text('1か月未満'), findsOneWidget);
      expect(find.text('半年〜1年'), findsOneWidget);
      // こころは先月買ったので、今月積んだ本には入らない
      expect(find.text('積んだ本 0冊　読み始めた本 1冊'), findsOneWidget);
      expect(find.textContaining('金額の分からない'), findsNothing);
    });

    testWidgets('積読が無ければ、その旨と今月の増減だけを出す', (WidgetTester tester) async {
      await tester.pumpWidget(
        _buildApp(
          now: DateTime(2026, 12, 20),
          books: [
            _book(
              'a',
              ReadingStatus.completed,
              createdAt: DateTime(2026, 12, 2),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.text('積読の本はありません'));

      expect(find.text('積んだ本 1冊　読み始めた本 0冊'), findsOneWidget);
      expect(find.text('いちばん長い積読'), findsNothing);
    });
  });

  group('積み上げた高さ', () {
    testWidgets('総ページ数の入った本が無ければ案内を出す', (WidgetTester tester) async {
      await tester.pumpWidget(
        _buildApp(
          books: [
            _book('a', ReadingStatus.completed, completedAt: DateTime(2026)),
            _book('b', ReadingStatus.reading, totalPages: 300),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await _scrollTo(tester, find.text('総ページ数を入れると、積み上げた高さを表示します'));
      expect(find.text('積み上げた高さ'), findsOneWidget);
      expect(find.text('読んだ本を積み上げると'), findsNothing);
    });

    testWidgets('読んだ本・積読の山・今年の分の高さと、くらべるものを出す', (WidgetTester tester) async {
      final now = DateTime.now();
      await tester.pumpWidget(
        _buildApp(
          books: [
            // 今年読了 2,400ページ = 12cm、去年読了 34,000ページ = 1.7m → 合計 1.82m
            _book(
              'this-year',
              ReadingStatus.completed,
              completedAt: DateTime(now.year),
              totalPages: 2400,
            ),
            _book(
              'last-year',
              ReadingStatus.completed,
              completedAt: DateTime(now.year - 1, 6),
              totalPages: 34000,
            ),
            _book(
              'unknown',
              ReadingStatus.completed,
              completedAt: DateTime(now.year),
            ),
            // 積読 600ページ = 3cm
            _book('tsundoku', ReadingStatus.tsundoku, totalPages: 600),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await _scrollTo(tester, find.text('今年読んだ分'));
      expect(find.text('読んだ本を積み上げると'), findsOneWidget);
      expect(find.text('1.82m'), findsOneWidget);
      expect(find.text('2冊・36,400ページ'), findsOneWidget);
      expect(find.text('大人（約1.7m）の1.1倍'), findsOneWidget);
      expect(find.text('あと3.18mでキリン（約5m）'), findsOneWidget);
      // 読んだ本と今年の分の両方に出る
      expect(find.text('ページ数が未入力の1冊は含みません'), findsNWidgets(2));

      expect(find.text('積読の山'), findsOneWidget);
      expect(find.text('3.0cm'), findsOneWidget);
      expect(find.text('1冊・600ページ'), findsOneWidget);
      expect(find.text('12.0cm'), findsOneWidget);
      expect(find.text('1冊・2,400ページ'), findsOneWidget);
    });
  });
}
