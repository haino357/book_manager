import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_schedule.dart';
import 'package:book_manager/services/local_notification_service.dart';

/// 次に知らせる日時（オフの予定でも求める。1回だけの予定で、過ぎていれば null）
DateTime? nextScheduleTime(ReadingSchedule schedule, DateTime now) {
  if (!schedule.isRepeating) {
    final date = schedule.date;
    final at = date == null ? null : _timeOn(schedule, date);
    return at != null && at.isAfter(now) ? at : null;
  }
  return [
    for (final weekday in schedule.weekdays)
      _nextOnWeekday(schedule, weekday, now),
  ].reduce((a, b) => b.isBefore(a) ? b : a);
}

/// 予定が使う予約の件数（毎日・1回だけは1件、曜日を選ぶと曜日の数）
int scheduleReservationCount(ReadingSchedule schedule, DateTime now) {
  if (!schedule.isEnabled || nextScheduleTime(schedule, now) == null) {
    return 0;
  }
  return schedule.isRepeating && !schedule.isEveryDay
      ? schedule.weekdays.length
      : 1;
}

/// 予定から、端末に予約する通知を作る
///
/// くり返す予定は端末のくり返しの予約を使うので、アプリを開かなくても続く。
List<ScheduledNotification> planScheduleNotifications({
  required Iterable<ReadingSchedule> schedules,
  required Iterable<Book> books,
  required DateTime now,
}) {
  final booksById = {for (final book in books) book.id: book};
  return [
    for (final schedule in schedules)
      if (schedule.isEnabled)
        ..._notificationsOf(schedule, booksById[schedule.bookId], now),
  ];
}

Iterable<ScheduledNotification> _notificationsOf(
  ReadingSchedule schedule,
  Book? book,
  DateTime now,
) sync* {
  ScheduledNotification notification(
    DateTime at,
    NotificationRepeat repeat, [
    int weekday = 0,
  ]) => ScheduledNotification(
    // 予定ごとに10ずつ使い、曜日ごとの予約を区別する
    number: schedule.id * 10 + weekday,
    at: at,
    title: schedule.title,
    body: AppStrings.readingScheduleBody(
      // 読み終えた本は、もう一度読み始めるまで「読みましょう」と書かない
      book == null || book.status == ReadingStatus.completed
          ? null
          : book.title,
      schedule.durationMinutes,
    ),
    bookId: book?.id,
    repeat: repeat,
  );

  if (schedule.isRepeating && !schedule.isEveryDay) {
    for (final weekday in schedule.weekdays) {
      yield notification(
        _nextOnWeekday(schedule, weekday, now),
        NotificationRepeat.weekly,
        weekday,
      );
    }
    return;
  }
  final at = nextScheduleTime(schedule, now);
  if (at != null) {
    yield notification(
      at,
      schedule.isRepeating ? NotificationRepeat.daily : NotificationRepeat.none,
    );
  }
}

DateTime _nextOnWeekday(ReadingSchedule schedule, int weekday, DateTime now) {
  final days = (weekday - now.weekday) % DateTime.daysPerWeek;
  final at = _timeOn(schedule, now, days);
  return at.isAfter(now)
      ? at
      : _timeOn(schedule, now, days + DateTime.daysPerWeek);
}

DateTime _timeOn(ReadingSchedule schedule, DateTime day, [int addDays = 0]) =>
    DateTime(
      day.year,
      day.month,
      // 夏時間の切り替えでずれないよう、日数を直接足す
      day.day + addDays,
      schedule.hour,
      schedule.minute,
    );
