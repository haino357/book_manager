import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/clock_provider.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/providers/reading_reminder_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/repositories/reading_log_repository.dart';
import 'package:book_manager/services/local_notification_service.dart';
import 'package:book_manager/utils/reading_reminder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeBooksNotifier extends BooksNotifier {
  @override
  Future<List<Book>> build() async => [
    Book(
      id: 'a',
      title: 'こころ',
      author: '',
      status: ReadingStatus.reading,
      createdAt: DateTime(2026),
    ),
  ];
}

class _FakeReadingLogRepository extends ReadingLogRepository {
  final dates = <DateTime>[DateTime(2026, 12, 21)];

  @override
  Future<List<DateTime>> getReadDates() async => [...dates];

  @override
  Future<int> getStreakDays({DateTime? today}) async => 1;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences preferences;
  late _FakeReadingLogRepository logs;

  ProviderContainer createContainer() {
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        booksProvider.overrideWith(_FakeBooksNotifier.new),
        readingLogRepositoryProvider.overrideWithValue(logs),
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 22, 12)),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    logs = _FakeReadingLogRepository();
  });

  test('初めはオフで、21:00・毎日', () {
    final settings = createContainer().read(readingReminderSettingsProvider);

    expect(settings.enabled, isFalse);
    expect((settings.hour, settings.minute), (21, 0));
    expect(settings.weekdays, ReadingReminderSettings.allWeekdays);
  });

  test('変えた設定は、次に開いたときも残る', () async {
    final notifier = createContainer().read(
      readingReminderSettingsProvider.notifier,
    );
    await notifier.setEnabled(enabled: true);
    await notifier.setTime(hour: 7, minute: 5);
    await notifier.toggleWeekday(6);

    final settings = createContainer().read(readingReminderSettingsProvider);
    expect(settings.enabled, isTrue);
    expect((settings.hour, settings.minute), (7, 5));
    expect(settings.weekdays, {1, 2, 3, 4, 5, 7});
    expect(settings.since, DateTime(2026, 12, 22));
  });

  test('最後の1つの曜日は外せない', () async {
    final container = createContainer();
    final notifier = container.read(readingReminderSettingsProvider.notifier);
    for (var weekday = 1; weekday <= 7; weekday++) {
      await notifier.toggleWeekday(weekday);
    }

    expect(container.read(readingReminderSettingsProvider).weekdays, {7});
  });

  test('読書記録を足すと、今日の分を除いて予定を作り直す', () async {
    final container = createContainer();
    await container
        .read(readingReminderSettingsProvider.notifier)
        .setEnabled(enabled: true);
    container.listen(readingReminderPlanProvider, (previous, next) {});
    final before = await container.read(readingReminderPlanProvider.future);
    expect(before.first.at, DateTime(2026, 12, 22, 21));

    logs.dates.add(DateTime(2026, 12, 22));
    container.invalidate(readingStreakProvider);
    final after = await container.read(readingReminderPlanProvider.future);

    expect(after.first.at, DateTime(2026, 12, 23, 21));
  });

  test('通知の番号は日付ごとに決まり、連続した日で重ならない', () {
    final notifications = toScheduledNotifications([
      for (final day in [22, 23])
        ReadingReminder(
          at: DateTime(2026, 12, day, 0, 5),
          bookId: 'a',
          title: 'こころ',
          streakDays: 2,
        ),
    ]);

    expect(notifications[1].number, notifications[0].number + 1);
    expect(
      NotificationKind.readingReminder.owns(
        NotificationKind.readingReminder.idBase + notifications[0].number,
      ),
      isTrue,
    );
    expect(notifications.first.body, '『こころ』の続きを読みませんか？ 今日読むと連続2日目です');
    expect(notifications.first.bookId, 'a');
  });

  test('iOS の上限（64件）を超えて予約する組み合わせにしない', () {
    final total = NotificationKind.values.fold(0, (sum, k) => sum + k.maxCount);
    expect(total, lessThanOrEqualTo(64));
  });
}
