import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/clock_provider.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/providers/stalled_book_reminder_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/services/local_notification_service.dart';
import 'package:book_manager/utils/reading_reminder.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// 端末の通知とのやり取りのプロバイダー（テストでは差し替える）
final localNotificationServiceProvider = Provider<LocalNotificationService>((
  ref,
) {
  final service = LocalNotificationService();
  ref.onDispose(service.dispose);
  return service;
});

/// 通知が端末で許可されているか（アプリに戻ったときに読み直す）
final notificationPermissionProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(localNotificationServiceProvider).hasPermission(),
);

/// 毎日の読書通知の設定（端末に保存する。初期値はオフ・21:00・毎日）
class ReadingReminderSettingsNotifier
    extends Notifier<ReadingReminderSettings> {
  static const _enabledKey = 'reading_reminder_enabled';
  static const _timeKey = 'reading_reminder_minutes';
  static const _weekdaysKey = 'reading_reminder_weekdays';
  static const _sinceKey = 'reading_reminder_since';

  @override
  ReadingReminderSettings build() {
    final preferences = ref.read(sharedPreferencesProvider);
    const initial = ReadingReminderSettings();
    final minutes = preferences.getInt(_timeKey);
    final weekdays = preferences
        .getStringList(_weekdaysKey)
        ?.map(int.tryParse)
        .nonNulls
        .toSet();
    final since = preferences.getInt(_sinceKey);
    return ReadingReminderSettings(
      enabled: preferences.getBool(_enabledKey) ?? initial.enabled,
      hour: minutes == null ? initial.hour : minutes ~/ 60,
      minute: minutes == null ? initial.minute : minutes % 60,
      weekdays: weekdays == null || weekdays.isEmpty
          ? initial.weekdays
          : weekdays,
      since: since == null ? null : DateTime.fromMillisecondsSinceEpoch(since),
    );
  }

  /// オン・オフを変えて保存する
  Future<void> setEnabled({required bool enabled}) =>
      _save(state.copyWith(enabled: enabled));

  /// 通知する時刻を変えて保存する
  Future<void> setTime({required int hour, required int minute}) =>
      _save(state.copyWith(hour: hour, minute: minute));

  /// 通知する曜日を付け外しして保存する（最後の1つは外さない）
  Future<void> toggleWeekday(int weekday) async {
    final weekdays = {...state.weekdays};
    if (!weekdays.remove(weekday)) {
      weekdays.add(weekday);
    }
    if (weekdays.isNotEmpty) {
      await _save(state.copyWith(weekdays: weekdays));
    }
  }

  Future<void> _save(ReadingReminderSettings settings) async {
    // 記録が無くて止まっていた通知も、設定を変えたら始め直す
    final since = ReadingLog.normalizeDate(ref.read(clockProvider)());
    state = settings.copyWith(since: since);
    final preferences = ref.read(sharedPreferencesProvider);
    await preferences.setBool(_enabledKey, settings.enabled);
    await preferences.setInt(_timeKey, settings.hour * 60 + settings.minute);
    await preferences.setStringList(_weekdaysKey, [
      for (final weekday in settings.weekdays.toList()..sort()) '$weekday',
    ]);
    await preferences.setInt(_sinceKey, since.millisecondsSinceEpoch);
  }
}

final readingReminderSettingsProvider =
    NotifierProvider<ReadingReminderSettingsNotifier, ReadingReminderSettings>(
      ReadingReminderSettingsNotifier.new,
    );

/// 予約する読書通知（設定・本・読書記録・読みかけの本の通知の予定が変わると作り直す）
final readingReminderPlanProvider = FutureProvider<List<ReadingReminder>>((
  ref,
) async {
  final settings = ref.watch(readingReminderSettingsProvider);
  if (!settings.enabled) {
    return const [];
  }
  final books = await ref.watch(booksProvider.future);
  // 読書記録を足したり消したりすると連続読書日数が読み直されるので、それに合わせる
  await ref.watch(readingStreakProvider.future);
  final readDates = await ref.read(readingLogRepositoryProvider).getReadDates();
  final stalled = await ref.watch(stalledBookReminderPlanProvider.future);
  return planReadingReminders(
    settings: settings,
    books: books,
    readDates: readDates,
    now: ref.read(clockProvider)(),
    skipDates: [for (final reminder in stalled) reminder.at],
  );
});

/// 読書通知を、端末に予約する形にする
List<ScheduledNotification> toScheduledNotifications(
  Iterable<ReadingReminder> reminders,
) => [
  for (final reminder in reminders)
    ScheduledNotification(
      number: ScheduledNotification.numberOfDay(reminder.at),
      at: reminder.at,
      title: AppStrings.readingReminderTitle,
      body: AppStrings.readingReminderBody(reminder.title, reminder.streakDays),
      bookId: reminder.bookId,
    ),
];
