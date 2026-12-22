import 'dart:async';

import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/models/reading_schedule.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/clock_provider.dart';
import 'package:book_manager/providers/purchase_info_provider.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/providers/reading_reminder_provider.dart';
import 'package:book_manager/providers/reading_schedule_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/repositories/reading_log_repository.dart';
import 'package:book_manager/repositories/reading_schedule_repository.dart';
import 'package:book_manager/services/local_notification_service.dart';
import 'package:book_manager/utils/reading_streak.dart';
import 'package:book_manager/widgets/read_today.dart';
import 'package:book_manager/widgets/reading_reminder_listener.dart';
import 'package:book_manager/widgets/reading_reminder_tiles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 予約された内容を覚えるだけのサービス（端末の通知に触れない）
class _FakeNotificationService extends LocalNotificationService {
  _FakeNotificationService({this.supported = true});

  final bool supported;
  bool granted = true;
  var requests = 0;
  var openedSettings = 0;

  /// 毎日の読書通知の予約（呼ばれた順）
  final replaced = <List<ScheduledNotification>>[];

  /// 読みかけの本の通知の予約（呼ばれた順）
  final replacedStalled = <List<ScheduledNotification>>[];

  /// 読書スケジュールの予約（呼ばれた順）
  final replacedSchedules = <List<ScheduledNotification>>[];
  final taps = StreamController<String>.broadcast();

  @override
  Future<void> dispose() => taps.close();

  @override
  bool get isSupported => supported;

  @override
  Stream<String> bookTaps() => taps.stream;

  @override
  Future<bool> requestPermission() async {
    requests++;
    return granted;
  }

  @override
  Future<bool> hasPermission() async => granted;

  @override
  Future<void> openSettings() async => openedSettings++;

  @override
  Future<void> replaceAll(
    NotificationKind kind,
    List<ScheduledNotification> notifications,
  ) async => switch (kind) {
    NotificationKind.readingReminder => replaced,
    NotificationKind.stalledBook => replacedStalled,
    NotificationKind.readingSchedule => replacedSchedules,
  }.add(notifications);
}

final _reading = [
  Book(
    id: 'old',
    title: '前に読んだ本',
    author: '',
    status: ReadingStatus.reading,
    createdAt: DateTime(2026),
  ),
  Book(
    id: 'new',
    title: 'こころ',
    author: '夏目漱石',
    status: ReadingStatus.reading,
    createdAt: DateTime(2026, 2),
  ),
];

class _FakeBooksNotifier extends BooksNotifier {
  _FakeBooksNotifier(this.books);
  final List<Book> books;

  @override
  Future<List<Book>> build() async => books;
}

/// メモリ上の読書記録
class _FakeReadingLogRepository extends ReadingLogRepository {
  final logs = <ReadingLog>[];
  var _nextId = 1;

  @override
  Future<ReadingLog> addLog({required DateTime date, String? bookId}) async {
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
  Future<void> deleteLog(int id) async =>
      logs.removeWhere((log) => log.id == id);

  @override
  Future<List<ReadingLog>> getLogsByMonth(int year, int month) async => [
    for (final log in logs)
      if (log.date.year == year && log.date.month == month) log,
  ];

  @override
  Future<List<DateTime>> getReadDates() async => [
    for (final log in logs) log.date,
  ];

  @override
  Future<int> getStreakDays({DateTime? today}) async =>
      calculateStreak(await getReadDates(), today: today!);
}

/// 予定が1つも無いリポジトリ
class _FakeReadingScheduleRepository extends ReadingScheduleRepository {
  @override
  Future<List<ReadingSchedule>> getAll() async => const [];
}

void main() {
  late SharedPreferences preferences;
  late _FakeNotificationService service;
  late _FakeReadingLogRepository logs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    service = _FakeNotificationService();
    logs = _FakeReadingLogRepository();
    await logs.addLog(date: DateTime(2026, 12, 21), bookId: 'old');
  });

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    List<Book>? books,
  }) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    addTearDown(service.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          localNotificationServiceProvider.overrideWithValue(service),
          booksProvider.overrideWith(
            () => _FakeBooksNotifier(books ?? _reading),
          ),
          readingLogRepositoryProvider.overrideWithValue(logs),
          readingScheduleRepositoryProvider.overrideWithValue(
            _FakeReadingScheduleRepository(),
          ),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 22, 12)),
          bookMemosProvider('new').overrideWith((ref) async => []),
          readingHistoriesProvider('new').overrideWith((ref) async => []),
          purchaseInfosProvider('new').overrideWith((ref) async => []),
        ],
        child: MaterialApp(
          navigatorKey: navigatorKey,
          builder: (context, child) => ReadingReminderListener(
            navigatorKey: navigatorKey,
            child: child!,
          ),
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('設定', () {
    testWidgets('オンにすると許可を求めて予約し、オフにすると全て取り消す', (tester) async {
      await pump(tester, const NotificationSettingsTiles());
      expect(find.text('通知する時刻'), findsNothing);

      await tester.tap(find.text('毎日の読書通知'));
      await tester.pumpAndSettle();
      expect(service.requests, 1);
      expect(service.replaced.last.first.at, DateTime(2026, 12, 22, 21));
      expect(service.replaced.last.first.bookId, 'new');
      expect(find.text('21:00'), findsOneWidget);
      expect(find.text('次の通知: 12/22（火）21:00'), findsOneWidget);

      await tester.tap(find.text('毎日の読書通知'));
      await tester.pumpAndSettle();
      expect(service.replaced.last, isEmpty);
      expect(find.text('通知する時刻'), findsNothing);
    });

    testWidgets('許可されなければオフのままにし、端末の設定へ案内する', (tester) async {
      service.granted = false;
      await pump(tester, const NotificationSettingsTiles());

      await tester.tap(find.text('毎日の読書通知'));
      await tester.pumpAndSettle();

      expect(find.text('通知する時刻'), findsNothing);
      expect(find.text('端末の設定で通知が許可されていません'), findsOneWidget);
      await tester.tap(find.text('設定を開く'));
      expect(service.openedSettings, 1);
    });

    testWidgets('オンのあとで許可が外れていたら知らせる', (tester) async {
      await preferences.setBool('reading_reminder_enabled', true);
      service.granted = false;
      await pump(tester, const NotificationSettingsTiles());

      await tester.tap(find.text('端末の設定で通知が許可されていません'));
      expect(service.openedSettings, 1);
    });

    testWidgets('曜日を外すと、その曜日を除いて予約し直す', (tester) async {
      await preferences.setBool('reading_reminder_enabled', true);
      await pump(tester, const NotificationSettingsTiles());

      await tester.tap(find.widgetWithText(FilterChip, '火'));
      await tester.pumpAndSettle();

      expect(service.replaced.last.first.at, DateTime(2026, 12, 23, 21));
      expect(find.text('次の通知: 12/23（水）21:00'), findsOneWidget);
    });

    testWidgets('読書中の本が無ければ、通知しない理由を出す', (tester) async {
      await preferences.setBool('reading_reminder_enabled', true);
      await pump(tester, const NotificationSettingsTiles(), books: []);

      expect(service.replaced.last, isEmpty);
      expect(find.text('読書中の本が無いため、今は通知しません'), findsOneWidget);
    });
  });

  group('読みかけの本の通知の設定', () {
    testWidgets('オンにすると許可を求めて予約し、オフにすると全て取り消す', (tester) async {
      await pump(tester, const NotificationSettingsTiles());
      expect(find.text('知らせるまでの日数'), findsNothing);

      await tester.tap(find.text('読みかけの本の通知'));
      await tester.pumpAndSettle();
      expect(service.requests, 1);
      // 2冊とも14日を過ぎているので、次の時刻に1件にまとめる
      expect(service.replacedStalled.last, hasLength(3));
      final first = service.replacedStalled.last.first;
      expect(first.at, DateTime(2026, 12, 22, 21));
      expect(first.bookId, 'old');
      expect(first.body, contains('ほかにも1冊あります'));
      expect(find.text('次の通知: 12/22（火）21:00'), findsOneWidget);

      await tester.tap(find.text('読みかけの本の通知'));
      await tester.pumpAndSettle();
      expect(service.replacedStalled.last, isEmpty);
      expect(find.text('知らせるまでの日数'), findsNothing);
    });

    testWidgets('日数を選ぶと、その間隔で予約し直す', (tester) async {
      await preferences.setBool('stalled_book_reminder_enabled', true);
      await pump(tester, const NotificationSettingsTiles());

      await tester.tap(find.widgetWithText(ChoiceChip, '7日'));
      await tester.pumpAndSettle();

      expect(service.replacedStalled.last.map((n) => n.at.day), [22, 29, 5]);
    });

    testWidgets('両方オンなら、同じ日は読みかけの本の通知だけにする', (tester) async {
      await preferences.setBool('reading_reminder_enabled', true);
      await pump(tester, const NotificationSettingsTiles());
      expect(service.replaced.last.first.at, DateTime(2026, 12, 22, 21));

      await tester.tap(find.text('読みかけの本の通知'));
      await tester.pumpAndSettle();

      expect(service.replacedStalled.last.first.at.day, 22);
      expect(service.replaced.last.first.at, DateTime(2026, 12, 23, 21));
    });

    testWidgets('両方オンで許可が外れていても、案内は1つだけ出す', (tester) async {
      await preferences.setBool('reading_reminder_enabled', true);
      await preferences.setBool('stalled_book_reminder_enabled', true);
      service.granted = false;
      await pump(tester, const NotificationSettingsTiles());

      expect(find.text('端末の設定で通知が許可されていません'), findsOneWidget);
    });

    testWidgets('通知しないときは、その理由を出す', (tester) async {
      await preferences.setBool('stalled_book_reminder_enabled', true);
      await pump(tester, const NotificationSettingsTiles());
      // どちらの本も、3回知らせる期間を過ぎている
      expect(service.replacedStalled.last, isEmpty);
      expect(find.textContaining('もう3回ずつ知らせました'), findsOneWidget);
    });

    testWidgets('幅が狭く文字が大きくても崩れない', (tester) async {
      tester.view
        ..physicalSize = const Size(320, 1600)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await preferences.setBool('reading_reminder_enabled', true);
      await preferences.setBool('stalled_book_reminder_enabled', true);
      await pump(tester, const NotificationSettingsTiles());

      expect(tester.takeException(), isNull);
    });
  });

  group('今日読んだ', () {
    testWidgets('本棚で押すと最後に更新した本を記録し、今日の通知だけ取り消す。取り消すと元に戻る', (tester) async {
      await preferences.setBool('reading_reminder_enabled', true);
      await pump(tester, const ReadTodayBar());
      expect(find.text('連続1日'), findsOneWidget);

      await tester.tap(find.text('今日読んだ'));
      await tester.pumpAndSettle();
      expect(logs.logs.last.bookId, 'new');
      expect(logs.logs.last.date, DateTime(2026, 12, 22));
      expect(find.text('連続2日'), findsOneWidget);
      expect(find.text('今日は記録済み'), findsOneWidget);
      expect(find.text('『こころ』を今日の読書に記録しました'), findsOneWidget);
      expect(service.replaced.last.first.at, DateTime(2026, 12, 23, 21));

      await tester.tap(find.text('取り消す'));
      await tester.pumpAndSettle();
      expect(logs.logs, hasLength(1));
      expect(find.text('連続1日'), findsOneWidget);
      expect(find.text('今日読んだ'), findsOneWidget);
      expect(service.replaced.last.first.at, DateTime(2026, 12, 22, 21));
    });

    testWidgets('読書中の本が無ければ、本を指定せずに記録する', (tester) async {
      logs.logs.clear();
      await pump(tester, const ReadTodayBar(), books: []);
      expect(find.text('今日から始めましょう'), findsOneWidget);

      await tester.tap(find.text('今日読んだ'));
      await tester.pumpAndSettle();

      expect(logs.logs.single.bookId, isNull);
      expect(find.text('連続1日'), findsOneWidget);
    });

    testWidgets('詳細画面のボタンは、その本を今日記録したかで変わる', (tester) async {
      await logs.addLog(date: DateTime(2026, 12, 22), bookId: 'old');
      await pump(
        tester,
        Column(
          children: [for (final book in _reading) ReadTodayButton(book: book)],
        ),
      );
      expect(find.text('今日は記録済み'), findsOneWidget);

      await tester.tap(find.text('今日読んだ'));
      await tester.pumpAndSettle();

      expect(logs.logs.last.bookId, 'new');
      expect(find.text('今日は記録済み'), findsNWidgets(2));
    });
  });

  testWidgets('通知をタップしたら、その本の詳細画面を開く（何度押しても重ならない）', (tester) async {
    await pump(tester, const Text('本棚'));

    service.taps.add('new');
    await tester.pumpAndSettle();
    service.taps.add('new');
    await tester.pumpAndSettle();
    expect(find.text('本の詳細'), findsOneWidget);

    Navigator.of(tester.element(find.text('本の詳細'))).pop();
    await tester.pumpAndSettle();
    expect(find.text('本棚'), findsOneWidget);
  });

  testWidgets('通知を使えない環境では何もしない', (tester) async {
    service = _FakeNotificationService(supported: false);
    await preferences.setBool('reading_reminder_enabled', true);
    await pump(tester, const Text('本棚'));

    expect(service.replaced, isEmpty);
  });
}
