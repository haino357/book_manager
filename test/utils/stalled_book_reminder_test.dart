import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/utils/stalled_book_reminder.dart';
import 'package:flutter_test/flutter_test.dart';

Book _book(
  String id,
  DateTime updatedAt, {
  ReadingStatus status = ReadingStatus.reading,
}) => Book(
  id: id,
  title: '本$id',
  author: '',
  status: status,
  createdAt: DateTime(2026),
  updatedAt: updatedAt,
);

void main() {
  final now = DateTime(2026, 12, 22, 12);
  final settings = StalledBookReminderSettings(
    enabled: true,
    since: DateTime(2026, 12),
  );

  List<StalledBookReminder> plan(
    List<Book> books, {
    StalledBookReminderSettings? of,
    DateTime? at,
  }) => planStalledBookReminders(
    settings: of ?? settings,
    books: books,
    now: at ?? now,
  );

  test('最後の更新から設定の日数がたった日の時刻に、同じ間隔で3回まで予約する', () {
    final reminders = plan([_book('a', DateTime(2026, 12, 20, 8, 30))]);

    expect(reminders.map((r) => r.at), [
      DateTime(2027, 1, 3, 21),
      DateTime(2027, 1, 17, 21),
      DateTime(2027, 1, 31, 21),
    ]);
    expect(reminders.map((r) => r.stalledDays), [14, 28, 42]);
    expect(reminders.first.bookId, 'a');
  });

  test('日数と時刻を変えると、それに合わせる', () {
    final reminders = plan([
      _book('a', DateTime(2026, 12, 20)),
    ], of: settings.copyWith(days: 7, hour: 8, minute: 15));

    expect(reminders.first.at, DateTime(2026, 12, 27, 8, 15));
    expect(reminders[1].at, DateTime(2027, 1, 3, 8, 15));
  });

  test('知らせた分は除き、3回知らせたら更新するまで予約しない', () {
    final book = _book('a', DateTime(2026, 12, 2));

    expect(plan([book], at: DateTime(2026, 12, 20)), hasLength(2));
    expect(plan([book], at: DateTime(2027, 1, 14)), isEmpty);
    expect(
      plan([
        _book('a', DateTime(2027, 1, 14)),
      ], at: DateTime(2027, 1, 14)).first.at,
      DateTime(2027, 1, 28, 21),
    );
  });

  test('時刻を過ぎた今日の分も、予定には残す', () {
    final reminders = plan([
      _book('a', DateTime(2026, 12, 8)),
    ], at: DateTime(2026, 12, 22, 22));

    expect(reminders.first.at, DateTime(2026, 12, 22, 21));
  });

  test('オンにしたときに日数を過ぎている本は、次の時刻に知らせる', () {
    final book = _book('a', DateTime(2026, 9));

    final beforeTime = plan([
      book,
    ], of: settings.copyWith(since: DateTime(2026, 12, 22, 12)));
    expect(beforeTime.map((r) => r.at), [
      DateTime(2026, 12, 22, 21),
      DateTime(2027, 1, 5, 21),
      DateTime(2027, 1, 19, 21),
    ]);
    expect(beforeTime.first.stalledDays, 112);

    final afterTime = plan(
      [book],
      of: settings.copyWith(since: DateTime(2026, 12, 22, 21)),
      at: DateTime(2026, 12, 22, 21),
    );
    expect(afterTime.first.at, DateTime(2026, 12, 23, 21));
  });

  test('同じ日の本は1件にまとめ、いちばん長く更新していない本を出す', () {
    final reminders = plan([
      _book('a', DateTime(2026, 12, 5)),
      _book('b', DateTime(2026, 11, 3)),
      _book('c', DateTime(2026, 12, 21)),
    ], of: settings.copyWith(since: DateTime(2026, 12, 22, 12)));

    expect(reminders.first.bookId, 'b');
    expect(reminders.first.stalledDays, 49);
    expect(reminders.first.otherCount, 1);
    expect(
      reminders.map((r) => r.at).toSet(),
      hasLength(reminders.length),
      reason: '1日に1件まで',
    );
    expect(reminders[1].bookId, 'c');
    expect(reminders[1].at, DateTime(2027, 1, 4, 21));
  });

  test('オフのとき・読書中でない本は予約しない', () {
    final book = _book('a', DateTime(2026, 12, 20));
    expect(plan([book], of: settings.copyWith(enabled: false)), isEmpty);
    expect(
      plan([
        for (final status in ReadingStatus.values)
          if (status != ReadingStatus.reading)
            _book(status.name, DateTime(2026, 12, 20), status: status),
      ]),
      isEmpty,
    );
  });

  test('通知の文には、ほかの本があるときだけ冊数を入れる', () {
    expect(
      AppStrings.stalledBookReminderBody('こころ', 14, 0),
      '『こころ』が14日止まっています。続きを読みませんか？',
    );
    expect(
      AppStrings.stalledBookReminderBody('こころ', 20, 2),
      '『こころ』が20日止まっています。続きを読みませんか？ ほかにも2冊あります',
    );
  });
}
