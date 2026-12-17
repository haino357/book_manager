import 'package:book_manager/constants/app_strings.dart';
import 'package:material_ui/material_ui.dart';

/// 1日に表示するマーカーの最大数
const _maxMarkers = 3;

/// 読書記録用の月表示カレンダー
///
/// 記録のある日にドットを表示する。今日より後の日は選択できず、
/// 今月より先の月には進めない。
class ReadingCalendar extends StatelessWidget {
  const ReadingCalendar({
    super.key,
    required this.month,
    required this.today,
    required this.selectedDay,
    required this.logCounts,
    required this.onDaySelected,
    required this.onMonthChanged,
  });

  /// 表示する月（月初の日付）
  final DateTime month;

  /// 今日（時刻は 00:00:00）
  final DateTime today;

  /// 選択中の日（時刻は 00:00:00）
  final DateTime selectedDay;

  /// 日付（00:00:00）ごとの記録数
  final Map<DateTime, int> logCounts;

  final ValueChanged<DateTime> onDaySelected;

  /// 月が切り替わったとき（引数は新しい月の月初）
  final ValueChanged<DateTime> onMonthChanged;

  @override
  Widget build(BuildContext context) {
    final canGoNext = month.isBefore(DateTime(today.year, today.month));

    return Column(
      children: [
        // 年月と前月・翌月ボタン
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              tooltip: AppStrings.previousMonth,
              onPressed: () =>
                  onMonthChanged(DateTime(month.year, month.month - 1)),
            ),
            Expanded(
              child: Text(
                AppStrings.yearMonth(month),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              tooltip: AppStrings.nextMonth,
              onPressed: canGoNext
                  ? () => onMonthChanged(DateTime(month.year, month.month + 1))
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 4),
        // 曜日
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Text(
                  AppStrings.weekdayLabels[i],
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: _weekdayColor(i + 1)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        // 日付
        for (final week in _weeks())
          Row(
            children: [
              for (final day in week)
                Expanded(
                  child: day == null
                      ? const SizedBox(height: 48)
                      : _DayCell(
                          key: ValueKey(
                            'calendar_day_${day.year}-${day.month}-${day.day}',
                          ),
                          day: day,
                          isToday: day == today,
                          isSelected: day == selectedDay,
                          isEnabled: !day.isAfter(today),
                          logCount: logCounts[day] ?? 0,
                          onTap: () => onDaySelected(day),
                        ),
                ),
            ],
          ),
      ],
    );
  }

  /// 月の日付を週ごとに分ける（月の前後の空白は null）
  List<List<DateTime?>> _weeks() {
    final leadingBlanks = DateTime(month.year, month.month).weekday - 1;
    // 翌月の0日 = 今月の末日
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final cells = <DateTime?>[
      for (var i = 0; i < leadingBlanks; i++) null,
      for (var d = 1; d <= daysInMonth; d++)
        DateTime(month.year, month.month, d),
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    return [for (var i = 0; i < cells.length; i += 7) cells.sublist(i, i + 7)];
  }
}

/// 土曜は青、日曜は赤
Color? _weekdayColor(int weekday) {
  return switch (weekday) {
    DateTime.saturday => Colors.blue,
    DateTime.sunday => Colors.red,
    _ => null,
  };
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    super.key,
    required this.day,
    required this.isToday,
    required this.isSelected,
    required this.isEnabled,
    required this.logCount,
    required this.onTap,
  });

  final DateTime day;
  final bool isToday;
  final bool isSelected;
  final bool isEnabled;
  final int logCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final Color? background;
    final Color? textColor;
    if (isSelected) {
      background = colorScheme.primary;
      textColor = colorScheme.onPrimary;
    } else if (isToday) {
      background = colorScheme.primary.withValues(alpha: 0.2);
      textColor = null;
    } else {
      background = null;
      textColor = isEnabled
          ? _weekdayColor(day.weekday)
          : colorScheme.onSurface.withValues(alpha: 0.38);
    }

    return Semantics(
      label: AppStrings.calendarDaySemantics(day, logCount),
      selected: isSelected,
      button: isEnabled,
      excludeSemantics: true,
      child: InkWell(
        onTap: isEnabled ? onTap : null,
        customBorder: const CircleBorder(),
        child: SizedBox(
          height: 48,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: background,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${day.day}',
                  style: TextStyle(
                    color: textColor,
                    fontWeight: isToday ? FontWeight.bold : null,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              // 記録のある日はドットを表示（最大3つ）
              SizedBox(
                height: 6,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < logCount && i < _maxMarkers; i++)
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: Colors.green[600],
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
