import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/clock_provider.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/providers/reading_reminder_provider.dart';
import 'package:book_manager/providers/stalled_book_reminder_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/repositories/reading_log_repository.dart';
import 'package:book_manager/services/local_notification_service.dart';
import 'package:book_manager/utils/stalled_book_reminder.dart';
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
      updatedAt: DateTime(2026, 12, 17),
    ),
  ];
}

class _FakeReadingLogRepository extends ReadingLogRepository {
  @override
  Future<List<DateTime>> getReadDates() async => [DateTime(2026, 12, 17)];

  @override
  Future<int> getStreakDays({DateTime? today}) async => 0;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences preferences;
  var now = DateTime(2026, 12, 22, 12);

  ProviderContainer createContainer() {
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        booksProvider.overrideWith(_FakeBooksNotifier.new),
        readingLogRepositoryProvider.overrideWithValue(
          _FakeReadingLogRepository(),
        ),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() async {
    now = DateTime(2026, 12, 22, 12);
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
  });

  test('初めはオフで、14日・21:00', () {
    final settings = createContainer().read(
      stalledBookReminderSettingsProvider,
    );

    expect(settings.enabled, isFalse);
    expect(settings.days, 14);
    expect((settings.hour, settings.minute), (21, 0));
  });

  test('変えた設定は、次に開いたときも残る。時刻だけの変更では数え直さない', () async {
    final notifier = createContainer().read(
      stalledBookReminderSettingsProvider.notifier,
    );
    await notifier.setEnabled(enabled: true);
    await notifier.setDays(30);
    now = DateTime(2026, 12, 25);
    await notifier.setTime(hour: 7, minute: 5);

    final settings = createContainer().read(
      stalledBookReminderSettingsProvider,
    );
    expect(settings.enabled, isTrue);
    expect(settings.days, 30);
    expect((settings.hour, settings.minute), (7, 5));
    expect(settings.since, DateTime(2026, 12, 22, 12));
  });

  test('毎日の読書通知は、読みかけの本の通知と同じ日を除く', () async {
    final container = createContainer();
    await container
        .read(readingReminderSettingsProvider.notifier)
        .setEnabled(enabled: true);
    final stalled = container.read(
      stalledBookReminderSettingsProvider.notifier,
    );
    Future<List<int>> dailyDays() async => [
      for (final reminder in await container.read(
        readingReminderPlanProvider.future,
      ))
        reminder.at.day,
    ];
    expect(await dailyDays(), [22, 23, 24, 25, 26, 27, 28, 29]);

    await stalled.setDays(7);
    await stalled.setEnabled(enabled: true);

    expect(await dailyDays(), [22, 23, 25, 26, 27, 28, 29]);

    // 読みかけの本を知らせたあとにアプリを開いても、その日の毎日の通知は戻らない
    await stalled.setTime(hour: 20, minute: 0);
    now = DateTime(2026, 12, 24, 20, 30);
    container
      ..invalidate(stalledBookReminderPlanProvider)
      ..invalidate(readingReminderPlanProvider);
    expect(await dailyDays(), [25, 26, 27, 28, 29]);
  });

  test('過ぎた時刻の分は予約せず、番号は種類の範囲に収まる', () {
    const kind = NotificationKind.stalledBook;
    final notifications = toStalledBookNotifications([
      for (final day in [22, 29])
        StalledBookReminder(
          at: DateTime(2026, 12, day, 21),
          bookId: 'a',
          title: 'こころ',
          stalledDays: 14,
        ),
    ], now: DateTime(2026, 12, 22, 21));

    expect(notifications.single.at, DateTime(2026, 12, 29, 21));
    expect(notifications.single.bookId, 'a');
    final id = kind.idBase + notifications.single.number;
    expect(NotificationKind.values.where((k) => k.owns(id)), [kind]);
  });
}
