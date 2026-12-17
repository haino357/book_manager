import 'package:book_manager/widgets/reading_calendar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final today = DateTime(2026, 3, 12);

  Future<void> pumpCalendar(
    WidgetTester tester, {
    required DateTime month,
    Map<DateTime, int> logCounts = const {},
    ValueChanged<DateTime>? onDaySelected,
    ValueChanged<DateTime>? onMonthChanged,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReadingCalendar(
            month: month,
            today: today,
            selectedDay: today,
            logCounts: logCounts,
            onDaySelected: onDaySelected ?? (_) {},
            onMonthChanged: onMonthChanged ?? (_) {},
          ),
        ),
      ),
    );
  }

  Finder dayCell(int year, int month, int day) {
    return find.byKey(ValueKey('calendar_day_$year-$month-$day'));
  }

  testWidgets('月曜始まりで月の全日を表示する', (WidgetTester tester) async {
    // 2026年3月1日は日曜日
    await pumpCalendar(tester, month: DateTime(2026, 3));

    expect(find.text('2026年3月'), findsOneWidget);
    expect(dayCell(2026, 3, 1), findsOneWidget);
    expect(dayCell(2026, 3, 31), findsOneWidget);
    expect(dayCell(2026, 4, 1), findsNothing);
    // 1日（日曜）は1週目の右端、2日（月曜）は2週目の左端
    expect(
      tester.getTopLeft(dayCell(2026, 3, 2)).dy,
      greaterThan(tester.getTopLeft(dayCell(2026, 3, 1)).dy),
    );
    expect(
      tester.getTopLeft(dayCell(2026, 3, 2)).dx,
      lessThan(tester.getTopLeft(dayCell(2026, 3, 1)).dx),
    );
  });

  testWidgets('今日以前の日はタップで選択でき、未来の日は選択できない', (WidgetTester tester) async {
    DateTime? selected;
    await pumpCalendar(
      tester,
      month: DateTime(2026, 3),
      onDaySelected: (day) => selected = day,
    );

    await tester.tap(dayCell(2026, 3, 13));
    expect(selected, isNull);

    await tester.tap(dayCell(2026, 3, 5));
    expect(selected, DateTime(2026, 3, 5));
  });

  testWidgets('記録数に応じて最大3つのドットを表示する', (WidgetTester tester) async {
    await pumpCalendar(
      tester,
      month: DateTime(2026, 3),
      logCounts: {DateTime(2026, 3, 5): 1, DateTime(2026, 3, 6): 5},
    );

    int dots(int day) {
      return find
          .descendant(
            of: dayCell(2026, 3, day),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Container &&
                  widget.constraints?.maxWidth == 5 &&
                  widget.margin != null,
            ),
          )
          .evaluate()
          .length;
    }

    expect(dots(4), 0);
    expect(dots(5), 1);
    expect(dots(6), 3);
  });

  testWidgets('今月より先には進めず、前月には戻れる', (WidgetTester tester) async {
    DateTime? changed;
    await pumpCalendar(
      tester,
      month: DateTime(2026, 3),
      onMonthChanged: (month) => changed = month,
    );

    await tester.tap(find.byTooltip('次の月'));
    expect(changed, isNull);

    await tester.tap(find.byTooltip('前の月'));
    expect(changed, DateTime(2026, 2));
  });

  testWidgets('過去の月なら翌月に進める（年をまたぐ）', (WidgetTester tester) async {
    DateTime? changed;
    await pumpCalendar(
      tester,
      month: DateTime(2025, 12),
      onMonthChanged: (month) => changed = month,
    );

    await tester.tap(find.byTooltip('次の月'));
    expect(changed, DateTime(2026));
  });
}
