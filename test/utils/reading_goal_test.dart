import 'package:book_manager/utils/reading_goal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('countCompletionsIn', () {
    final dates = [
      DateTime(2025, 12, 31, 23, 59),
      DateTime(2026),
      DateTime(2026, 11, 30, 23, 59),
      DateTime(2026, 12),
      DateTime(2026, 12, 31, 23, 59),
      DateTime(2027),
      // 去年の同じ月
      DateTime(2025, 12, 10),
    ];
    final now = DateTime(2026, 12, 22);

    test('年は1月1日から12月31日までを数える', () {
      expect(countCompletionsIn(ReadingGoalPeriod.year, dates, now: now), 4);
    });

    test('月はその年のその月だけを数える', () {
      expect(countCompletionsIn(ReadingGoalPeriod.month, dates, now: now), 2);
    });
  });

  group('projectYearEndCount', () {
    test('年の初めからの1日あたりの冊数で、年末の冊数を出す', () {
      // 7月2日は183日目
      expect(projectYearEndCount(20, now: DateTime(2026, 7, 2)), 40);
      expect(projectYearEndCount(32, now: DateTime(2026, 12, 31)), 32);
    });

    test('うるう年は366日で数える', () {
      // 2月29日は60日目
      expect(projectYearEndCount(10, now: DateTime(2028, 2, 29)), 61);
    });

    test('年が明けて間もないとき・まだ0冊のときは出さない', () {
      expect(projectYearEndCount(1, now: DateTime(2026, 1, 13)), isNull);
      expect(projectYearEndCount(1, now: DateTime(2026, 1, 14)), 26);
      expect(projectYearEndCount(0, now: DateTime(2026, 7)), isNull);
    });
  });

  group('newlyReachedPeriods', () {
    final now = DateTime(2026, 12, 22);
    final two = [DateTime(2026, 11), DateTime(2026, 12)];
    final three = [...two, DateTime(2026, 12, 22)];

    List<ReadingGoalPeriod> reached(
      List<DateTime> before,
      List<DateTime> after, {
      int? yearly,
      int? monthly,
    }) => newlyReachedPeriods(
      before: before,
      after: after,
      goals: ReadingGoals(yearly: yearly, monthly: monthly),
      now: now,
    );

    test('冊数が目標に届いた期間を返す', () {
      expect(reached(two, three, yearly: 3), [ReadingGoalPeriod.year]);
      expect(reached(two, three, yearly: 3, monthly: 2), [
        ReadingGoalPeriod.year,
        ReadingGoalPeriod.month,
      ]);
    });

    test('目標なし・まだ届かない・もう届いていたときは返さない', () {
      expect(reached(two, three), isEmpty);
      expect(reached(two, three, yearly: 4), isEmpty);
      expect(reached(two, three, yearly: 2), isEmpty);
      expect(reached(three, two, yearly: 3), isEmpty);
    });
  });
}
