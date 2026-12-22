import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/utils/home_widget_data.dart';
import 'package:book_manager/utils/reading_streak.dart';

/// 毎日の読書通知の設定
class ReadingReminderSettings {
  const ReadingReminderSettings({
    this.enabled = false,
    this.hour = 21,
    this.minute = 0,
    this.weekdays = allWeekdays,
    this.since,
  });

  static const allWeekdays = {1, 2, 3, 4, 5, 6, 7};

  final bool enabled;

  /// 通知する時刻（端末の時刻）
  final int hour;
  final int minute;

  /// 通知する曜日（DateTime.weekday の 1=月曜 〜 7=日曜）
  final Set<int> weekdays;

  /// 通知をオンにした日、または時刻・曜日を最後に変えた日
  final DateTime? since;

  ReadingReminderSettings copyWith({
    bool? enabled,
    int? hour,
    int? minute,
    Set<int>? weekdays,
    DateTime? since,
  }) {
    return ReadingReminderSettings(
      enabled: enabled ?? this.enabled,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      weekdays: weekdays ?? this.weekdays,
      since: since ?? this.since,
    );
  }
}

/// 予約する読書通知（1日分）
class ReadingReminder {
  const ReadingReminder({
    required this.at,
    required this.bookId,
    required this.title,
    required this.streakDays,
  });

  /// 通知する日時
  final DateTime at;

  /// 通知に出す本（タップで詳細画面を開く）
  final String bookId;
  final String title;

  /// その日に読むと何日連続になるか（その日を含む）
  final int streakDays;
}

/// 記録が無くても通知を続ける日数（これを過ぎたら、次に記録するまで通知しない）
const readingReminderMaxDays = 7;

/// 「今日読んだ」や通知の対象にする本（読書中のうち、最後に更新した本。無ければ null）
Book? currentReadingBook(Iterable<Book> books) {
  Book? latest;
  for (final book in books) {
    if (book.status == ReadingStatus.reading &&
        (latest == null || book.updatedAt.isAfter(latest.updatedAt))) {
      latest = book;
    }
  }
  return latest;
}

/// 今の本と読書記録から、予約する読書通知を日付の順に作る
///
/// 記録した日・通知しない曜日・過ぎた時刻は除く。予約は、最後に記録した日
/// （設定を変えた日のほうが新しければその日）の [readingReminderMaxDays] 日後まで
/// なので、記録が無いまま過ぎると予約が尽きて、通知は自然に止まる。
/// 読みかけの本の通知と同じ日に重ねないよう、[skipDates] の日も除く。
List<ReadingReminder> planReadingReminders({
  required ReadingReminderSettings settings,
  required Iterable<Book> books,
  required Iterable<DateTime> readDates,
  required DateTime now,
  Iterable<DateTime> skipDates = const [],
}) {
  final book = currentReadingBook(books);
  if (!settings.enabled || book == null) {
    return const [];
  }
  final today = ReadingLog.normalizeDate(now);
  final days = readDates.map(ReadingLog.normalizeDate).toSet();
  final skipDays = skipDates.map(ReadingLog.normalizeDate).toSet();
  final since = ReadingLog.normalizeDate(settings.since ?? today);
  final lastRead = lastReadDateOf(days, today: today);
  final base = lastRead != null && lastRead.isAfter(since) ? lastRead : since;
  final end = DateTime(
    base.year,
    base.month,
    base.day + readingReminderMaxDays,
  );

  final reminders = <ReadingReminder>[];
  for (
    var day = today;
    !day.isAfter(end) && reminders.length <= readingReminderMaxDays;
    // 夏時間の切り替えでずれないよう、日数を直接足す
    day = DateTime(day.year, day.month, day.day + 1)
  ) {
    final at = DateTime(
      day.year,
      day.month,
      day.day,
      settings.hour,
      settings.minute,
    );
    if (days.contains(day) ||
        skipDays.contains(day) ||
        !settings.weekdays.contains(day.weekday) ||
        !at.isAfter(now)) {
      continue;
    }
    reminders.add(
      ReadingReminder(
        at: at,
        bookId: book.id,
        title: book.title,
        streakDays: calculateStreak({...days, day}, today: day),
      ),
    );
  }
  return reminders;
}
