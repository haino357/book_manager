import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/utils/reading_reminder.dart';
import 'package:flutter_test/flutter_test.dart';

Book _book(
  String id, {
  ReadingStatus status = ReadingStatus.reading,
  DateTime? updatedAt,
}) => Book(
  id: id,
  title: '本$id',
  author: '',
  status: status,
  createdAt: DateTime(2026),
  updatedAt: updatedAt,
);

void main() {
  // 2026/12/22 は火曜日
  final now = DateTime(2026, 12, 22, 12);
  final settings = ReadingReminderSettings(
    enabled: true,
    since: DateTime(2026, 12),
  );

  List<ReadingReminder> plan({
    ReadingReminderSettings? of,
    List<Book>? books,
    List<DateTime> readDates = const [],
    DateTime? at,
  }) => planReadingReminders(
    settings: of ?? settings,
    books: books ?? [_book('a')],
    readDates: readDates,
    now: at ?? now,
  );

  List<int> daysOf(List<ReadingReminder> reminders) => [
    for (final reminder in reminders) reminder.at.day,
  ];

  test('昨日まで記録していれば、今日から最後の記録の7日後まで予約する', () {
    final reminders = plan(
      readDates: [DateTime(2026, 12, 20), DateTime(2026, 12, 21)],
    );

    expect(daysOf(reminders), [22, 23, 24, 25, 26, 27, 28]);
    expect(reminders.first.at, DateTime(2026, 12, 22, 21));
    // 今日読めば3日連続。明日は、今日の記録が無ければ1日目に戻る
    expect(reminders.map((r) => r.streakDays), [3, 1, 1, 1, 1, 1, 1]);
  });

  test('今日を記録したら今日の分だけ無くなり、明日からは予約する', () {
    final reminders = plan(
      readDates: [DateTime(2026, 12, 21), DateTime(2026, 12, 22)],
    );

    expect(daysOf(reminders), [23, 24, 25, 26, 27, 28, 29]);
    expect(reminders.first.streakDays, 3);
  });

  test('今日の通知の時刻を過ぎていたら、明日から予約する', () {
    final reminders = plan(
      readDates: [DateTime(2026, 12, 21)],
      at: DateTime(2026, 12, 22, 21),
    );

    expect(daysOf(reminders).first, 23);
  });

  test('7日続けて記録が無ければ止まり、記録するとまた予約する', () {
    expect(plan(readDates: [DateTime(2026, 12, 15)]), hasLength(1));
    expect(plan(readDates: [DateTime(2026, 12, 14)]), isEmpty);
    expect(
      plan(readDates: [DateTime(2026, 12, 14), DateTime(2026, 12, 22)]),
      hasLength(7),
    );
  });

  test('記録が無くても、オンにした日・設定を変えた日から7日後までは予約する', () {
    final reminders = plan(
      of: settings.copyWith(since: DateTime(2026, 12, 22)),
      readDates: [DateTime(2026, 11, 3)],
    );

    expect(daysOf(reminders), [22, 23, 24, 25, 26, 27, 28, 29]);
  });

  test('選んだ曜日だけ予約する（今日の分を過ぎていても、来週の同じ曜日が入る）', () {
    final weekend = plan(
      of: settings.copyWith(weekdays: {6, 7}),
      readDates: [DateTime(2026, 12, 21)],
    );
    expect(daysOf(weekend), [26, 27]);

    final tuesday = plan(
      of: settings.copyWith(weekdays: {2}, since: DateTime(2026, 12, 22)),
      at: DateTime(2026, 12, 22, 22),
    );
    expect(daysOf(tuesday), [29]);
  });

  test('オフのとき・読書中の本が無いときは予約しない', () {
    expect(plan(of: settings.copyWith(enabled: false)), isEmpty);
    expect(
      plan(
        of: settings.copyWith(since: DateTime(2026, 12, 22)),
        books: [_book('a', status: ReadingStatus.tsundoku)],
      ),
      isEmpty,
    );
  });

  test('先の日付の記録があっても、最後の記録は今日までで数え、その日は予約しない', () {
    final reminders = plan(
      readDates: [DateTime(2026, 12, 21), DateTime(2026, 12, 24)],
    );

    expect(daysOf(reminders), [22, 23, 25, 26, 27, 28]);
  });

  test('読書中の本が複数あれば、最後に更新した本にする', () {
    final book = currentReadingBook([
      _book('a', updatedAt: DateTime(2026, 12)),
      _book('b', updatedAt: DateTime(2026, 12, 20)),
      _book(
        'c',
        status: ReadingStatus.completed,
        updatedAt: DateTime(2026, 12, 22),
      ),
    ]);

    expect(book?.id, 'b');
  });

  test('通知の文には、2日以上続くときだけ連続日数を入れる', () {
    expect(
      AppStrings.readingReminderBody('こころ', 12),
      '『こころ』の続きを読みませんか？ 今日読むと連続12日目です',
    );
    expect(AppStrings.readingReminderBody('こころ', 1), '『こころ』の続きを読みませんか？');
  });
}
