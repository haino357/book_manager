import 'package:book_manager/models/reading_log.dart';

/// 読書アクティビティの濃さ（その日に読んだページ数で決める）
///
/// 後から読む量が変わっても、過ぎた日の色が変わらないよう、決まったページ数で区切る。
enum ReadingActivityLevel {
  /// 記録なし
  none(0),

  /// 記録あり（ページ数が無い日・[low] より少ない日を含む）
  lowest(0),
  low(20),
  high(50),
  highest(100);

  const ReadingActivityLevel(this.minPages);

  /// この濃さになるページ数の下限
  final int minPages;

  /// 記録のある日のページ数（分からなければ null）から濃さを決める
  static ReadingActivityLevel ofPages(int? pages) {
    final value = pages ?? 0;
    return switch (value) {
      _ when value >= highest.minPages => highest,
      _ when value >= high.minPages => high,
      _ when value >= low.minPages => low,
      _ => lowest,
    };
  }
}

/// 直近1年の、日ごとの読んだページ数
class ReadingActivity {
  ReadingActivity._(
    this._pagesByDay, {
    required this.today,
    required this.firstDay,
  });

  /// [today] までの1年分をまとめる（範囲の外の記録は数えない）
  factory ReadingActivity.of(
    Iterable<ReadingLog> logs, {
    required DateTime today,
  }) {
    final last = ReadingLog.normalizeDate(today);
    final first = firstDayOf(last);
    final pagesByDay = <DateTime, int?>{};
    for (final log in logs) {
      if (log.date.isBefore(first) || log.date.isAfter(last)) {
        continue;
      }
      final current = pagesByDay[log.date];
      final pages = log.pages;
      // ページ数の無い記録だけの日は null のまま残す
      pagesByDay[log.date] = pages == null ? current : (current ?? 0) + pages;
    }
    return ReadingActivity._(pagesByDay, today: last, firstDay: first);
  }

  /// 出す日数（1年分）
  static const dayCount = 365;

  /// 週（列）の数。365日は、何曜日から始まっても53週にまたがる
  static const weekCount = 53;

  /// [today] までの1年の最初の日
  static DateTime firstDayOf(DateTime today) =>
      DateTime(today.year, today.month, today.day - (dayCount - 1));

  final DateTime today;
  final DateTime firstDay;

  /// 記録のある日とページ数（ページ数が分からない日は null）
  final Map<DateTime, int?> _pagesByDay;

  /// 記録のある日の数
  int get readingDays => _pagesByDay.length;

  /// 読んだページ数の合計
  int get totalPages =>
      _pagesByDay.values.fold(0, (total, pages) => total + (pages ?? 0));

  bool hasLog(DateTime day) => _pagesByDay.containsKey(day);

  /// その日に読んだページ数（記録が無い・ページ数が分からないときは null）
  int? pagesOn(DateTime day) => _pagesByDay[day];

  ReadingActivityLevel levelOn(DateTime day) => hasLog(day)
      ? ReadingActivityLevel.ofPages(pagesOn(day))
      : ReadingActivityLevel.none;

  /// [week] 列目（0 が最も古い週）・[weekday] 行目（0 が月曜）の日。範囲の外は null
  DateTime? dayAt(int week, int weekday) {
    if (week < 0 || week >= weekCount || weekday < 0 || weekday > 6) {
      return null;
    }
    final offset = week * 7 + weekday - (firstDay.weekday - 1);
    if (offset < 0 || offset >= dayCount) {
      return null;
    }
    return DateTime(firstDay.year, firstDay.month, firstDay.day + offset);
  }

  /// 月の見出しを出す列と、その月（1日を含む週に出す）
  List<({int week, int month})> get monthLabels => [
    for (var week = 0; week < weekCount; week++)
      for (var weekday = 0; weekday < 7; weekday++)
        if (dayAt(week, weekday) case final day? when day.day == 1)
          (week: week, month: day.month),
  ];
}
