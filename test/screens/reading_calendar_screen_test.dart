import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/repositories/reading_log_repository.dart';
import 'package:book_manager/screens/reading_calendar_screen.dart';
import 'package:book_manager/utils/reading_streak.dart';
import 'package:book_manager/widgets/book_cover_image.dart';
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
    // 本物のリポジトリと同じく、同じ日・同じ本は記録しない
    if (logs.any((log) => log.date == date && log.bookId == bookId)) {
      throw DuplicateReadingLogException(date: date, bookId: bookId);
    }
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
          _book('b3', '三四郎', ReadingStatus.tsundoku),
          _book('b4', '坊っちゃん', ReadingStatus.wishlist),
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

    await tester.tap(find.bySemanticsLabel('こころ'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '記録'));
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

  group('本を選ぶシート', () {
    testWidgets('読書中・積読・読了の順に見出しを付けて並べ、未購入の本は出さない', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildApp(_FakeReadingLogRepository([])));
      await tester.pumpAndSettle();
      await tester.tap(find.text('記録する'));
      await tester.pumpAndSettle();

      final reading = tester.getTopLeft(find.text('読書中（1冊）')).dy;
      final tsundoku = tester.getTopLeft(find.text('積読（1冊）')).dy;
      final completed = tester.getTopLeft(find.text('読了（1冊）')).dy;
      expect(reading, lessThan(tsundoku));
      expect(tsundoku, lessThan(completed));
      expect(find.bySemanticsLabel('三四郎'), findsOneWidget);
      expect(find.bySemanticsLabel('坊っちゃん'), findsNothing);
      // 最初は「本を指定しない」を選んでいる
      expect(
        tester
            .widget<ListTile>(find.widgetWithText(ListTile, '本を指定しない'))
            .selected,
        isTrue,
      );
    });

    testWidgets('「本を指定しない」のまま記録できる', (WidgetTester tester) async {
      final repository = _FakeReadingLogRepository([]);
      await tester.pumpWidget(_buildApp(repository));
      await tester.pumpAndSettle();
      await tester.tap(find.text('記録する'));
      await tester.pumpAndSettle();

      // 本を選んでから「本を指定しない」に戻す
      await tester.tap(find.bySemanticsLabel('こころ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('本を指定しない'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '記録'));
      await tester.pumpAndSettle();

      expect(repository.logs.single.bookId, isNull);
      expect(find.text('本の指定なし'), findsOneWidget);
    });

    testWidgets('タイトルで絞り込める', (WidgetTester tester) async {
      await tester.pumpWidget(_buildApp(_FakeReadingLogRepository([])));
      await tester.pumpAndSettle();
      await tester.tap(find.text('記録する'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '三四');
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('三四郎'), findsOneWidget);
      expect(find.bySemanticsLabel('こころ'), findsNothing);
      expect(find.text('読書中（1冊）'), findsNothing);

      await tester.enterText(find.byType(TextField), 'ない本');
      await tester.pumpAndSettle();
      expect(find.text('該当する本が見つかりません'), findsOneWidget);
    });

    testWidgets('キャンセルしたら記録しない', (WidgetTester tester) async {
      final repository = _FakeReadingLogRepository([]);
      await tester.pumpWidget(_buildApp(repository));
      await tester.pumpAndSettle();
      await tester.tap(find.text('記録する'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('キャンセル'));
      await tester.pumpAndSettle();

      expect(repository.logs, isEmpty);
    });
  });

  testWidgets('記録の一覧で、本がある記録は表紙、本の指定なしはアイコンを出す', (WidgetTester tester) async {
    await tester.pumpWidget(
      _buildApp(
        _FakeReadingLogRepository([
          _log(1, _today, bookId: 'b1'),
          _log(2, _today),
        ]),
      ),
    );
    await tester.pumpAndSettle();

    final listTiles = find.ancestor(
      of: find.byType(BookCoverImage),
      matching: find.byType(ListTile),
    );
    expect(listTiles, findsOneWidget);
    expect(
      find.descendant(of: listTiles, matching: find.text('「吾輩は猫である」')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, '本の指定なし'),
        matching: find.byIcon(Icons.menu_book),
      ),
      findsOneWidget,
    );
  });

  group('同じ日の同じ本', () {
    testWidgets('その日に記録済みの本は「記録済み」として選べない', (WidgetTester tester) async {
      final repository = _FakeReadingLogRepository([
        _log(1, _today, bookId: 'b2'),
      ]);
      await tester.pumpWidget(_buildApp(repository));
      await tester.pumpAndSettle();
      await tester.tap(find.text('記録する'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('こころ（記録済み）'), findsOneWidget);
      expect(find.text('記録済み'), findsOneWidget);

      // 押しても選ばれず、「本を指定しない」のまま
      await tester.tap(find.bySemanticsLabel('こころ（記録済み）'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ListTile>(find.widgetWithText(ListTile, '本を指定しない'))
            .selected,
        isTrue,
      );
    });

    testWidgets('本の指定なしで記録済みなら、最初は何も選ばず、本を選ぶまで記録できない', (
      WidgetTester tester,
    ) async {
      final repository = _FakeReadingLogRepository([_log(1, _today)]);
      await tester.pumpWidget(_buildApp(repository));
      await tester.pumpAndSettle();
      await tester.tap(find.text('記録する'));
      await tester.pumpAndSettle();

      final noBook = tester.widget<ListTile>(
        find.widgetWithText(ListTile, '本を指定しない'),
      );
      expect(noBook.enabled, isFalse);
      expect(noBook.selected, isFalse);
      FilledButton recordButton() =>
          tester.widget<FilledButton>(find.widgetWithText(FilledButton, '記録'));
      expect(recordButton().onPressed, isNull);

      await tester.tap(find.bySemanticsLabel('こころ'));
      await tester.pumpAndSettle();
      expect(recordButton().onPressed, isNotNull);
      await tester.tap(find.widgetWithText(FilledButton, '記録'));
      await tester.pumpAndSettle();

      expect(repository.logs.map((log) => log.bookId), [null, 'b2']);
    });

    testWidgets('別の日なら、同じ本を記録できる', (WidgetTester tester) async {
      final repository = _FakeReadingLogRepository([
        _log(1, DateTime(2026, 3, 11), bookId: 'b2'),
      ]);
      await tester.pumpWidget(_buildApp(repository));
      await tester.pumpAndSettle();
      await tester.tap(find.text('記録する'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('こころ'), findsOneWidget);
      expect(find.text('記録済み'), findsNothing);
    });

    testWidgets('保存のときに重複が分かったら、その旨を表示する', (WidgetTester tester) async {
      final repository = _FakeReadingLogRepository([]);
      await tester.pumpWidget(_buildApp(repository));
      await tester.pumpAndSettle();
      await tester.tap(find.text('記録する'));
      await tester.pumpAndSettle();
      // シートを開いたあとに、別の場所で同じ記録ができた場合
      repository.logs.add(_log(9, _today));
      await tester.tap(find.widgetWithText(FilledButton, '記録'));
      await tester.pumpAndSettle();

      expect(find.text('この日はすでに記録しています'), findsOneWidget);
      expect(repository.logs, hasLength(1));
    });
  });

  testWidgets('本の更新から自動で付いた記録には「自動で記録」の印を出す', (WidgetTester tester) async {
    final repository = _FakeReadingLogRepository([
      _log(1, DateTime(2026, 3, 12), bookId: 'b1'),
      ReadingLog(
        id: 2,
        date: DateTime(2026, 3, 12),
        bookId: 'b2',
        createdAt: DateTime(2026, 3, 12),
        source: ReadingLogSource.auto,
      ),
    ]);
    await tester.pumpWidget(_buildApp(repository));
    await tester.pumpAndSettle();

    expect(find.text('自動で記録'), findsOneWidget);
    final autoTile = find.ancestor(
      of: find.text('自動で記録'),
      matching: find.byType(ListTile),
    );
    expect(
      find.descendant(of: autoTile, matching: find.text('「こころ」')),
      findsOneWidget,
    );
  });
}
