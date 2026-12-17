import 'package:book_manager/models/reading_log.dart';

/// 連続読書日数（ストリーク）を計算する
///
/// 今日から1日ずつさかのぼり、読書した日が途切れるまでの日数を数える。
/// 今日まだ記録していない場合は、昨日までの連続日数を返す
/// （その日が終わるまではストリークが途切れたとみなさない）。
int calculateStreak(Iterable<DateTime> readingDays, {required DateTime today}) {
  final days = readingDays.map(ReadingLog.normalizeDate).toSet();
  var day = ReadingLog.normalizeDate(today);
  if (!days.contains(day)) {
    day = _previousDay(day);
  }
  var streak = 0;
  while (days.contains(day)) {
    streak++;
    day = _previousDay(day);
  }
  return streak;
}

/// 前日（夏時間の切り替えでずれないよう、日数を直接減らす）
DateTime _previousDay(DateTime day) {
  return DateTime(day.year, day.month, day.day - 1);
}
