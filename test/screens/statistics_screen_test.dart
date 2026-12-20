import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/purchase_info.dart';
import 'package:book_manager/models/reading_history.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/purchase_info_provider.dart';
import 'package:book_manager/providers/statistics_provider.dart';
import 'package:book_manager/repositories/reading_history_repository.dart';
import 'package:book_manager/screens/statistics_screen.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
  DateTime? now,
}) {
  return ProviderScope(
    overrides: [
      booksProvider.overrideWith(() => _FakeBooksNotifier(books)),
      allPurchaseInfosProvider.overrideWith((ref) async => purchases),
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
  int? price,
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
    price: price,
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
  setUp(() {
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
    await tester.tap(find.text('年別'));
    await tester.pumpAndSettle();
    expect(find.text('${now.year - 6}〜${now.year}年で3冊'), findsOneWidget);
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
