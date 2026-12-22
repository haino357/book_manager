/// 読書の目標（冊数。null なら目標なし）
class ReadingGoals {
  const ReadingGoals({this.yearly, this.monthly});

  /// 年間の目標
  final int? yearly;

  /// 月間の目標
  final int? monthly;

  bool get isEmpty => yearly == null && monthly == null;

  int? of(ReadingGoalPeriod period) => switch (period) {
    ReadingGoalPeriod.year => yearly,
    ReadingGoalPeriod.month => monthly,
  };

  @override
  bool operator ==(Object other) =>
      other is ReadingGoals &&
      other.yearly == yearly &&
      other.monthly == monthly;

  @override
  int get hashCode => Object.hash(yearly, monthly);

  @override
  String toString() => 'ReadingGoals(yearly: $yearly, monthly: $monthly)';
}

/// 目標の期間
enum ReadingGoalPeriod {
  year,
  month;

  /// [now] の年・月に [date] が入っているか
  bool contains(DateTime date, {required DateTime now}) => switch (this) {
    ReadingGoalPeriod.year => date.year == now.year,
    ReadingGoalPeriod.month => date.year == now.year && date.month == now.month,
  };
}

/// [now] の年・月に読み終えた冊数
///
/// [completionDates] には、もう一度読んだ本の前の読了日も入れておく
/// （読み終えるたびに1冊と数える）。
int countCompletionsIn(
  ReadingGoalPeriod period,
  List<DateTime> completionDates, {
  required DateTime now,
}) => completionDates.where((date) => period.contains(date, now: now)).length;

/// 今のペースでの見込みを出し始めるまでの日数
///
/// 年の初めは、1冊読んだだけで「年末に365冊」のような数になるため。
const paceMinElapsedDays = 14;

/// 今のペースで読むと、年末に何冊になるか（四捨五入）
///
/// まだ読み終えた本が無いときと、年が明けて間もないときは null。
int? projectYearEndCount(int count, {required DateTime now}) {
  // 夏時間で日数がずれないよう、UTC の日付で数える
  final newYear = DateTime.utc(now.year);
  final elapsedDays =
      DateTime.utc(now.year, now.month, now.day).difference(newYear).inDays + 1;
  if (count == 0 || elapsedDays < paceMinElapsedDays) {
    return null;
  }
  final daysInYear = DateTime.utc(now.year + 1).difference(newYear).inDays;
  return (count * daysInYear / elapsedDays).round();
}

/// 読了日が [before] から [after] に変わって、新しく届いた目標の期間
///
/// 目標を下げて届いたことになった場合は、読了日が変わらないので含まない。
List<ReadingGoalPeriod> newlyReachedPeriods({
  required List<DateTime> before,
  required List<DateTime> after,
  required ReadingGoals goals,
  required DateTime now,
}) => [
  for (final period in ReadingGoalPeriod.values)
    if (goals.of(period) case final goal?)
      if (countCompletionsIn(period, before, now: now) < goal &&
          countCompletionsIn(period, after, now: now) >= goal)
        period,
];
