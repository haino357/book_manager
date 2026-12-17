import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_history.dart';
import 'package:book_manager/providers/books_provider.dart';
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
}) {
  return ProviderScope(
    overrides: [
      booksProvider.overrideWith(() => _FakeBooksNotifier(books)),
      readingHistoryRepositoryProvider.overrideWithValue(
        _FakeReadingHistoryRepository(histories),
      ),
    ],
    child: const MaterialApp(home: StatisticsScreen()),
  );
}

Book _book(String id, ReadingStatus status, {DateTime? completedAt}) {
  return Book(
    id: id,
    title: id,
    author: '',
    status: status,
    createdAt: DateTime(2026),
    completedAt: completedAt,
  );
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
}
