import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/repositories/reading_log_repository.dart';
import 'package:book_manager/screens/reading_calendar_screen.dart';
import 'package:book_manager/utils/reading_streak.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// テストの「今日」
final _today = DateTime(2026, 3, 12);

class _FakeBooksNotifier extends BooksNotifier {
  _FakeBooksNotifier(this._books);
  final List<Book> _books;

  @override
  Future<List<Book>> build() async => _books;
}

/// メモリ上で読書記録を保持するリポジトリ
class _FakeReadingLogRepository extends ReadingLogRepository {
  _FakeReadingLogRepository(this.logs);
  final List<ReadingLog> logs;
  var _nextId = 100;

  @override
  Future<ReadingLog> addLog({required DateTime date, String? bookId}) async {
    final log = ReadingLog(
      id: _nextId++,
      date: date,
      bookId: bookId,
      createdAt: date,
    );
    logs.add(log);
    return log;
  }

  @override
  Future<List<ReadingLog>> getLogsByMonth(int year, int month) async {
    return logs
        .where((log) => log.date.year == year && log.date.month == month)
        .toList();
  }

  @override
  Future<void> deleteLog(int id) async {
    logs.removeWhere((log) => log.id == id);
  }

  @override
  Future<int> getStreakDays({DateTime? today}) async {
    return calculateStreak(logs.map((log) => log.date), today: _today);
  }
}

Book _book(String id, String title, ReadingStatus status) {
  return Book(
    id: id,
    title: title,
    author: '',
    status: status,
    createdAt: DateTime(2026),
  );
}

ReadingLog _log(int id, DateTime date, {String? bookId}) {
  return ReadingLog(id: id, date: date, bookId: bookId, createdAt: date);
}

Widget _buildApp(_FakeReadingLogRepository repository) {
  return ProviderScope(
    overrides: [
      booksProvider.overrideWith(
        () => _FakeBooksNotifier([
          _book('b1', '吾輩は猫である', ReadingStatus.completed),
          _book('b2', 'こころ', ReadingStatus.reading),
        ]),
      ),
      readingLogRepositoryProvider.overrideWithValue(repository),
    ],
    child: MaterialApp(home: ReadingCalendarScreen(today: _today)),
  );
}

void main() {
  setUp(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .views
        .first;
    view.physicalSize = const Size(800, 1600);
    view.devicePixelRatio = 1;
  });

  tearDown(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .views
        .first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });

  testWidgets('今月の読書日数・連続読書日数と今日の記録を表示する', (WidgetTester tester) async {
    final repository = _FakeReadingLogRepository([
      _log(1, DateTime(2026, 3, 12), bookId: 'b1'),
      _log(2, DateTime(2026, 3, 12)),
      _log(3, DateTime(2026, 3, 11)),
      _log(4, DateTime(2026, 3, 5)),
      // 先月の記録は今月の読書日数に含めない
      _log(5, DateTime(2026, 2, 20)),
    ]);
    await tester.pumpWidget(_buildApp(repository));
    await tester.pumpAndSettle();

    expect(find.text('2026年3月'), findsOneWidget);
    expect(find.text('3月の読書'), findsOneWidget);
    expect(find.text('3日'), findsOneWidget); // 3/5, 3/11, 3/12
    expect(find.text('2日'), findsOneWidget); // 3/11〜3/12 の連続

    expect(find.text('3/12の記録'), findsOneWidget);
    expect(find.text('「吾輩は猫である」'), findsOneWidget);
    expect(find.text('本の指定なし'), findsOneWidget);
  });

  testWidgets('日付をタップするとその日の記録を表示する', (WidgetTester tester) async {
    final repository = _FakeReadingLogRepository([
      _log(1, DateTime(2026, 3, 5), bookId: 'b2'),
    ]);
    await tester.pumpWidget(_buildApp(repository));
    await tester.pumpAndSettle();

    expect(find.text('この日の記録はありません'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('calendar_day_2026-3-5')));
    await tester.pumpAndSettle();

    expect(find.text('3/5の記録'), findsOneWidget);
    expect(find.text('「こころ」'), findsOneWidget);
  });

  testWidgets('本を選んで読書を記録できる', (WidgetTester tester) async {
    final repository = _FakeReadingLogRepository([]);
    await tester.pumpWidget(_buildApp(repository));
    await tester.pumpAndSettle();

    await tester.tap(find.text('記録する'));
    await tester.pumpAndSettle();
    expect(find.text('3/12の読書を記録'), findsOneWidget);

    await tester.tap(find.text('指定しない'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('こころ').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('記録'));
    await tester.pumpAndSettle();

    expect(repository.logs.single.bookId, 'b2');
    expect(repository.logs.single.date, DateTime(2026, 3, 12));
    expect(find.text('「こころ」'), findsOneWidget);
    expect(find.text('1日'), findsNWidgets(2)); // 今月の読書・連続読書
  });

  testWidgets('記録を削除できる', (WidgetTester tester) async {
    final repository = _FakeReadingLogRepository([
      _log(1, DateTime(2026, 3, 12), bookId: 'b1'),
    ]);
    await tester.pumpWidget(_buildApp(repository));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('記録を削除'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '削除'));
    await tester.pumpAndSettle();

    expect(repository.logs, isEmpty);
    expect(find.text('この日の記録はありません'), findsOneWidget);
    expect(find.text('0日'), findsNWidgets(2));
  });

  testWidgets('前月に切り替えられる', (WidgetTester tester) async {
    final repository = _FakeReadingLogRepository([
      _log(1, DateTime(2026, 2, 20)),
    ]);
    await tester.pumpWidget(_buildApp(repository));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('前の月'));
    await tester.pumpAndSettle();

    expect(find.text('2026年2月'), findsOneWidget);
    expect(find.text('2月の読書'), findsOneWidget);
    expect(find.text('1日'), findsOneWidget);
  });
}
