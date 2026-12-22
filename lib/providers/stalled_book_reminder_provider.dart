import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/clock_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/services/local_notification_service.dart';
import 'package:book_manager/utils/stalled_book_reminder.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// 読みかけの本の通知の設定（端末に保存する。初期値はオフ・14日・21:00）
class StalledBookReminderSettingsNotifier
    extends Notifier<StalledBookReminderSettings> {
  static const _enabledKey = 'stalled_book_reminder_enabled';
  static const _daysKey = 'stalled_book_reminder_days';
  static const _timeKey = 'stalled_book_reminder_minutes';
  static const _sinceKey = 'stalled_book_reminder_since';

  @override
  StalledBookReminderSettings build() {
    final preferences = ref.read(sharedPreferencesProvider);
    const initial = StalledBookReminderSettings();
    final days = preferences.getInt(_daysKey);
    final minutes = preferences.getInt(_timeKey);
    final since = preferences.getInt(_sinceKey);
    return StalledBookReminderSettings(
      enabled: preferences.getBool(_enabledKey) ?? initial.enabled,
      days: days == null || days <= 0 ? initial.days : days,
      hour: minutes == null ? initial.hour : minutes ~/ 60,
      minute: minutes == null ? initial.minute : minutes % 60,
      since: since == null ? null : DateTime.fromMillisecondsSinceEpoch(since),
    );
  }

  /// オン・オフを変えて保存する
  Future<void> setEnabled({required bool enabled}) =>
      _save(state.copyWith(enabled: enabled, since: ref.read(clockProvider)()));

  /// 知らせるまでの日数を変えて保存する
  Future<void> setDays(int days) =>
      _save(state.copyWith(days: days, since: ref.read(clockProvider)()));

  /// 通知する時刻を変えて保存する（日にちは変えない）
  Future<void> setTime({required int hour, required int minute}) =>
      _save(state.copyWith(hour: hour, minute: minute));

  Future<void> _save(StalledBookReminderSettings settings) async {
    state = settings;
    final preferences = ref.read(sharedPreferencesProvider);
    await preferences.setBool(_enabledKey, settings.enabled);
    await preferences.setInt(_daysKey, settings.days);
    await preferences.setInt(_timeKey, settings.hour * 60 + settings.minute);
    final since = settings.since;
    if (since != null) {
      await preferences.setInt(_sinceKey, since.millisecondsSinceEpoch);
    }
  }
}

final stalledBookReminderSettingsProvider =
    NotifierProvider<
      StalledBookReminderSettingsNotifier,
      StalledBookReminderSettings
    >(StalledBookReminderSettingsNotifier.new);

/// 読みかけの本の通知の予定（設定・本が変わると作り直す。時刻を過ぎた今日の分も含む）
final stalledBookReminderPlanProvider =
    FutureProvider<List<StalledBookReminder>>((ref) async {
      final settings = ref.watch(stalledBookReminderSettingsProvider);
      if (!settings.enabled) {
        return const [];
      }
      return planStalledBookReminders(
        settings: settings,
        books: await ref.watch(booksProvider.future),
        now: ref.read(clockProvider)(),
      );
    });

/// 読みかけの本の通知を、端末に予約する形にする（[now] を過ぎたものは除く）
List<ScheduledNotification> toStalledBookNotifications(
  Iterable<StalledBookReminder> reminders, {
  required DateTime now,
}) => [
  for (final reminder in reminders)
    if (reminder.at.isAfter(now))
      ScheduledNotification(
        number: ScheduledNotification.numberOfDay(reminder.at),
        at: reminder.at,
        title: AppStrings.stalledBookReminderTitle,
        body: AppStrings.stalledBookReminderBody(
          reminder.title,
          reminder.stalledDays,
          reminder.otherCount,
        ),
        bookId: reminder.bookId,
      ),
];
