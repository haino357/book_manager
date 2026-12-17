import 'dart:math';

import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_history.dart';

/// 期間ごとの読了冊数
class CompletionCount {
  const CompletionCount({required this.period, required this.count});

  /// 期間の開始日（月別なら月初、年別なら年初）
  final DateTime period;
  final int count;

  @override
  bool operator ==(Object other) {
    return other is CompletionCount &&
        other.period == period &&
        other.count == count;
  }

  @override
  int get hashCode => Object.hash(period, count);

  @override
  String toString() => 'CompletionCount($period, $count)';
}

/// 読了日の一覧を集める
///
/// 現在読了ステータスの本の読了日に加え、再読前の読書履歴の読了日も含める
/// （同じ本を2回読了した場合は2冊として数える）。
List<DateTime> collectCompletionDates({
  required List<Book> books,
  required List<ReadingHistory> histories,
}) {
  return [
    for (final book in books)
      if (book.status == ReadingStatus.completed && book.completedAt != null)
        book.completedAt!,
    for (final history in histories)
      if (history.completedAt != null) history.completedAt!,
  ];
}

/// 直近 [months] か月の月別読了冊数（古い月から順に並ぶ）
List<CompletionCount> countMonthlyCompletions(
  List<DateTime> dates, {
  required DateTime now,
  int months = 12,
}) {
  final counts = <DateTime, int>{};
  for (final date in dates) {
    final key = DateTime(date.year, date.month);
    counts[key] = (counts[key] ?? 0) + 1;
  }
  return List.generate(months, (index) {
    // DateTime は 0 以下の月を前年に繰り下げて扱う
    final period = DateTime(now.year, now.month - (months - 1 - index));
    return CompletionCount(period: period, count: counts[period] ?? 0);
  });
}

/// 年別読了冊数（古い年から順に並ぶ）
///
/// 最初に読了した年から今年までを対象にする。ただし最低 [minYears] 年分、
/// 最大 [maxYears] 年分を表示する。
List<CompletionCount> countYearlyCompletions(
  List<DateTime> dates, {
  required DateTime now,
  int minYears = 5,
  int maxYears = 10,
}) {
  final counts = <int, int>{};
  for (final date in dates) {
    counts[date.year] = (counts[date.year] ?? 0) + 1;
  }
  final earliestYear = counts.keys.fold(now.year, min);
  final years = (now.year - earliestYear + 1).clamp(minYears, maxYears);
  return [
    for (var year = now.year - years + 1; year <= now.year; year++)
      CompletionCount(period: DateTime(year), count: counts[year] ?? 0),
  ];
}
