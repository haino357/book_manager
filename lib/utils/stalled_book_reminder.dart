import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_log.dart';

/// 読みかけの本の通知の設定
class StalledBookReminderSettings {
  const StalledBookReminderSettings({
    this.enabled = false,
    this.days = 14,
    this.hour = 21,
    this.minute = 0,
    this.since,
  });

  /// 選べる日数
  static const dayOptions = [7, 14, 30];

  final bool enabled;

  /// 本を更新しないまま何日たったら知らせるか（知らせたあとの間隔も同じ）
  final int days;

  /// 通知する時刻（端末の時刻）
  final int hour;
  final int minute;

  /// 通知をオンにした、または日数を変えた日時
  final DateTime? since;

  StalledBookReminderSettings copyWith({
    bool? enabled,
    int? days,
    int? hour,
    int? minute,
    DateTime? since,
  }) {
    return StalledBookReminderSettings(
      enabled: enabled ?? this.enabled,
      days: days ?? this.days,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      since: since ?? this.since,
    );
  }
}

/// 予約する読みかけの本の通知（1日分。同じ日に重なった本は1件にまとめる）
class StalledBookReminder {
  const StalledBookReminder({
    required this.at,
    required this.bookId,
    required this.title,
    required this.stalledDays,
    this.otherCount = 0,
  });

  /// 通知する日時
  final DateTime at;

  /// 通知に出す本（いちばん長く更新していない本。タップで詳細画面を開く）
  final String bookId;
  final String title;

  /// 通知する日に、最後の更新から何日たっているか
  final int stalledDays;

  /// 同じ日に知らせる、ほかの本の数
  final int otherCount;
}

/// 更新しないままの同じ本を知らせる回数（これを過ぎたら、次に更新するまで知らせない）
const stalledBookReminderMaxTimes = 3;

/// 今の本から、読みかけの本の通知の予定を日付の順に作る
///
/// 読書中の本ごとに、最後の更新から設定の日数がたつごとに知らせる。オンにした
/// ときにもう日数を過ぎている本は、そのあとの最初の時刻に知らせる。
/// 毎日の読書通知と同じ日に重ねないために使うので、時刻を過ぎた今日の分も含む。
List<StalledBookReminder> planStalledBookReminders({
  required StalledBookReminderSettings settings,
  required Iterable<Book> books,
  required DateTime now,
}) {
  if (!settings.enabled) {
    return const [];
  }
  DateTime timeOn(DateTime day, [int addDays = 0]) => DateTime(
    day.year,
    day.month,
    // 夏時間の切り替えでずれないよう、日数を直接足す
    day.day + addDays,
    settings.hour,
    settings.minute,
  );

  final today = ReadingLog.normalizeDate(now);
  final since = settings.since;
  final booksByTime = <DateTime, List<Book>>{};
  for (final book in books) {
    if (book.status != ReadingStatus.reading) {
      continue;
    }
    var first = timeOn(book.updatedAt, settings.days);
    if (since != null && first.isBefore(since)) {
      final sameDay = timeOn(since);
      first = sameDay.isAfter(since) ? sameDay : timeOn(since, 1);
    }
    for (var i = 0; i < stalledBookReminderMaxTimes; i++) {
      final at = timeOn(first, settings.days * i);
      if (!at.isBefore(today)) {
        (booksByTime[at] ??= []).add(book);
      }
    }
  }

  return [
    for (final at in booksByTime.keys.toList()..sort())
      _reminderFor(at, booksByTime[at]!),
  ];
}

StalledBookReminder _reminderFor(DateTime at, List<Book> books) {
  final book = books.reduce(
    (a, b) => b.updatedAt.isBefore(a.updatedAt) ? b : a,
  );
  return StalledBookReminder(
    at: at,
    bookId: book.id,
    title: book.title,
    stalledDays: _daysBetween(book.updatedAt, at),
    otherCount: books.length - 1,
  );
}

int _daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
