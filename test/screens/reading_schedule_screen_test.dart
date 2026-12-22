import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_schedule.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/clock_provider.dart';
import 'package:book_manager/providers/reading_reminder_provider.dart';
import 'package:book_manager/providers/reading_schedule_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/repositories/reading_schedule_repository.dart';
import 'package:book_manager/screens/reading_schedule_screen.dart';
import 'package:book_manager/services/local_notification_service.dart';
import 'package:book_manager/widgets/reading_reminder_listener.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeNotificationService extends LocalNotificationService {
  bool granted = true;
  var requests = 0;
  List<ScheduledNotification> reserved = [];

  @override
  bool get isSupported => true;

  @override
  Stream<String> bookTaps() => const Stream.empty();

  @override
  Future<bool> requestPermission() async {
    requests++;
    return granted;
  }

  @override
  Future<bool> hasPermission() async => granted;

  @override
  Future<void> replaceAll(
    NotificationKind kind,
    List<ScheduledNotification> notifications,
  ) async {
    if (kind == NotificationKind.readingSchedule) {
      reserved = notifications;
    }
  }
}

class _FakeBooksNotifier extends BooksNotifier {
  @override
  Future<List<Book>> build() async => [
    Book(
      id: 'a',
      title: 'こころ',
      author: '夏目漱石',
      status: ReadingStatus.reading,
      createdAt: DateTime(2026),
    ),
  ];
}

/// メモリ上の予定
class _FakeRepository extends ReadingScheduleRepository {
  final schedules = <ReadingSchedule>[];

  @override
  Future<List<ReadingSchedule>> getAll() async => [...schedules];

  @override
  Future<ReadingSchedule> add(ReadingSchedule schedule) async {
    final saved = schedule.copyWith(id: schedules.length + 1);
    schedules.add(saved);
    return saved;
  }

  @override
  Future<void> update(ReadingSchedule schedule) async =>
      schedules[schedules.indexWhere((s) => s.id == schedule.id)] = schedule;

  @override
  Future<void> setEnabled(int id, {required bool enabled}) async {
    final index = schedules.indexWhere((s) => s.id == id);
    schedules[index] = schedules[index].copyWith(isEnabled: enabled);
  }

  @override
  Future<void> delete(int id) async => schedules.removeWhere((s) => s.id == id);
}

void main() {
  late SharedPreferences preferences;
  late _FakeNotificationService service;
  late _FakeRepository repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    service = _FakeNotificationService();
    repository = _FakeRepository();
  });

  ReadingSchedule schedule({DateTime? date, bool isEnabled = true}) =>
      ReadingSchedule(
        id: 1,
        title: '朝の読書',
        hour: 7,
        minute: 0,
        weekdays: date == null ? ReadingSchedule.workdays : const {},
        date: date,
        durationMinutes: 30,
        bookId: 'a',
        isEnabled: isEnabled,
        createdAt: DateTime(2026),
      );

  Future<void> pump(WidgetTester tester, {Size? size}) async {
    if (size != null) {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          localNotificationServiceProvider.overrideWithValue(service),
          booksProvider.overrideWith(_FakeBooksNotifier.new),
          readingScheduleRepositoryProvider.overrideWithValue(repository),
          // 2026/12/22 は火曜日
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 22, 12)),
        ],
        child: MaterialApp(
          navigatorKey: navigatorKey,
          builder: (context, child) => ReadingReminderListener(
            navigatorKey: navigatorKey,
            child: child!,
          ),
          home: const ReadingScheduleScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('追加すると許可を求めて予約し、一覧に出る', (tester) async {
    await pump(tester, size: const Size(400, 1000));
    expect(find.text('スケジュールがありません'), findsOneWidget);

    await tester.tap(find.text('スケジュールを追加'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'スケジュール名'),
      '夜の読書',
    );
    await tester.tap(find.widgetWithText(ChoiceChip, '平日'));
    await tester.enterText(
      find.widgetWithText(TextFormField, '読む時間（任意）'),
      '30',
    );
    await tester.pumpAndSettle();
    expect(find.text('次の通知: 12/22（火）21:00'), findsOneWidget);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(service.requests, 1);
    expect(service.reserved, hasLength(5));
    expect(service.reserved.first.body, '30分、本を読みましょう');
    expect(find.text('夜の読書'), findsOneWidget);
    expect(find.text('平日 21:00・30分'), findsOneWidget);
  });

  testWidgets('名前が空なら「読書の時間」にし、本を選べる', (tester) async {
    await pump(tester, size: const Size(400, 1000));
    await tester.tap(find.text('スケジュールを追加'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('読む本'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('こころ'));
    await tester.pump();
    await tester.tap(find.text('選ぶ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('読書の時間'), findsOneWidget);
    expect(find.text('毎日 21:00\n『こころ』'), findsOneWidget);
    expect(service.reserved.single.body, '『こころ』を読みましょう');
    expect(service.reserved.single.bookId, 'a');
  });

  testWidgets('過ぎた日時は保存しない', (tester) async {
    repository.schedules.add(schedule(date: DateTime(2026, 12, 22)));
    await pump(tester, size: const Size(400, 1000));
    expect(find.textContaining('終了'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);

    await tester.tap(find.text('朝の読書'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('更新'));
    await tester.pumpAndSettle();
    expect(find.text('スケジュールを編集'), findsOneWidget);

    // くり返す予定に変えれば保存できる
    await tester.tap(find.text('くり返す'));
    await tester.pumpAndSettle();
    expect(find.text('次の通知: 12/23（水）7:00'), findsOneWidget);
    await tester.tap(find.text('更新'));
    await tester.pumpAndSettle();
    expect(repository.schedules.single.date, isNull);
    expect(service.reserved.single.repeat, NotificationRepeat.daily);
  });

  testWidgets('スイッチでオン・オフを変え、予約を取り消す・戻す', (tester) async {
    repository.schedules.add(schedule());
    await pump(tester);
    expect(service.reserved, hasLength(5));

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(service.reserved, isEmpty);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(service.reserved, hasLength(5));
  });

  testWidgets('削除すると、確かめてから予約も消す', (tester) async {
    repository.schedules.add(schedule());
    await pump(tester);
    await tester.tap(find.text('朝の読書'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('スケジュールを削除'));
    await tester.pumpAndSettle();
    expect(find.text('「朝の読書」を削除しますか？'), findsOneWidget);
    await tester.tap(find.text('削除'));
    await tester.pumpAndSettle();

    expect(find.text('スケジュールがありません'), findsOneWidget);
    expect(service.reserved, isEmpty);
  });

  testWidgets('通知が許可されなくても保存し、一覧で案内する', (tester) async {
    service.granted = false;
    await pump(tester, size: const Size(400, 1000));
    await tester.tap(find.text('スケジュールを追加'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('読書の時間'), findsOneWidget);
    expect(find.text('端末の設定で通知が許可されていません'), findsOneWidget);
  });

  testWidgets('スマートフォンの幅で、曜日が1行に並ぶ', (tester) async {
    repository.schedules.add(schedule());
    await pump(tester, size: const Size(360, 900));
    await tester.tap(find.text('朝の読書'));
    await tester.pumpAndSettle();

    double top(String label) =>
        tester.getTopLeft(find.widgetWithText(FilterChip, label)).dy;
    expect(top('日'), top('月'));

    // 押した曜日を外し、最後の1つは外さない
    for (final label in ['月', '火', '水', '木', '金']) {
      await tester.tap(find.widgetWithText(FilterChip, label));
      await tester.pumpAndSettle();
    }
    expect(
      tester
          .widgetList<FilterChip>(find.byType(FilterChip))
          .map((chip) => chip.selected),
      [false, false, false, false, true, false, false],
    );
  });

  testWidgets('幅が狭く文字が大きくても崩れない', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    repository.schedules.add(schedule());
    await pump(tester, size: const Size(320, 2000));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('朝の読書'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
