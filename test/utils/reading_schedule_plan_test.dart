import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_schedule.dart';
import 'package:book_manager/services/local_notification_service.dart';
import 'package:book_manager/utils/reading_schedule_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 2026/12/22 は火曜日
  final now = DateTime(2026, 12, 22, 12);

  ReadingSchedule schedule({
    int id = 1,
    Set<int> weekdays = ReadingSchedule.everyDay,
    DateTime? date,
    int hour = 7,
    String? bookId,
    int? durationMinutes,
    bool isEnabled = true,
  }) => ReadingSchedule(
    id: id,
    title: '朝の読書',
    hour: hour,
    minute: 30,
    weekdays: date == null ? weekdays : const {},
    date: date,
    bookId: bookId,
    durationMinutes: durationMinutes,
    isEnabled: isEnabled,
    createdAt: DateTime(2026),
  );

  Book book(ReadingStatus status) => Book(
    id: 'a',
    title: 'こころ',
    author: '',
    status: status,
    createdAt: DateTime(2026),
  );

  List<ScheduledNotification> plan(
    ReadingSchedule schedule, {
    List<Book> books = const [],
  }) =>
      planScheduleNotifications(schedules: [schedule], books: books, now: now);

  test('毎日は、くり返しの予約1件にする', () {
    final notification = plan(schedule()).single;

    expect(notification.at, DateTime(2026, 12, 23, 7, 30));
    expect(notification.repeat, NotificationRepeat.daily);
    expect(plan(schedule(hour: 20)).single.at, DateTime(2026, 12, 22, 20, 30));
  });

  test('曜日を選ぶと、曜日ごとに次の日から毎週くり返す', () {
    final notifications = plan(schedule(weekdays: {1, 2, 5}));

    expect(notifications.map((n) => n.at), [
      DateTime(2026, 12, 28, 7, 30),
      // 今日の時刻は過ぎているので、来週の火曜日
      DateTime(2026, 12, 29, 7, 30),
      DateTime(2026, 12, 25, 7, 30),
    ]);
    expect(notifications.map((n) => n.repeat).toSet(), {
      NotificationRepeat.weekly,
    });
    expect(notifications.map((n) => n.number), [11, 12, 15]);
  });

  test('1回だけの予定は1件で、過ぎていれば予約しない', () {
    final notification = plan(schedule(date: DateTime(2026, 12, 25))).single;
    expect(notification.at, DateTime(2026, 12, 25, 7, 30));
    expect(notification.repeat, NotificationRepeat.none);

    expect(plan(schedule(date: DateTime(2026, 12, 22))), isEmpty);
  });

  test('オフの予定は予約しない', () {
    expect(plan(schedule(isEnabled: false)), isEmpty);
  });

  test('本と時間を文に入れ、タップでその本を開く', () {
    final notification = plan(
      schedule(bookId: 'a', durationMinutes: 30),
      books: [book(ReadingStatus.tsundoku)],
    ).single;

    expect(notification.title, '朝の読書');
    expect(notification.body, '『こころ』を30分読みましょう');
    expect(notification.bookId, 'a');
  });

  test('削除した本・読み終えた本の書名は出さない', () {
    final deleted = plan(schedule(bookId: 'a')).single;
    expect(deleted.body, '本を読みましょう');
    expect(deleted.bookId, isNull);

    final completed = plan(
      schedule(bookId: 'a'),
      books: [book(ReadingStatus.completed)],
    ).single;
    expect(completed.body, '本を読みましょう');
    expect(completed.bookId, 'a');
  });

  test('使う予約の件数は、毎日と1回だけは1件、曜日を選ぶと曜日の数', () {
    int count(ReadingSchedule schedule) =>
        scheduleReservationCount(schedule, now);

    expect(count(schedule()), 1);
    expect(count(schedule(weekdays: ReadingSchedule.workdays)), 5);
    expect(count(schedule(date: DateTime(2026, 12, 25))), 1);
    expect(count(schedule(date: DateTime(2026, 12, 21))), 0);
    expect(count(schedule(isEnabled: false)), 0);
  });

  test('曜日の表し方', () {
    expect(AppStrings.weekdaysLabel(ReadingSchedule.everyDay), '毎日');
    expect(AppStrings.weekdaysLabel(ReadingSchedule.workdays), '平日');
    expect(AppStrings.weekdaysLabel(ReadingSchedule.weekend), '週末');
    expect(AppStrings.weekdaysLabel({5, 1, 3}), '月・水・金');
  });
}
