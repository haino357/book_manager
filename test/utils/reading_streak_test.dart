import 'package:book_manager/utils/reading_streak.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 3, 1, 9);

  group('calculateStreak', () {
    test('記録がなければ0日', () {
      expect(calculateStreak([], today: today), 0);
    });

    test('今日を含む連続日数を数える（月をまたぐ）', () {
      final days = [
        DateTime(2026, 3),
        DateTime(2026, 2, 28),
        DateTime(2026, 2, 27),
        // 1日空いているのでここで途切れる
        DateTime(2026, 2, 25),
      ];

      expect(calculateStreak(days, today: today), 3);
    });

    test('今日まだ記録していなければ昨日までの連続日数を数える', () {
      final days = [DateTime(2026, 2, 28), DateTime(2026, 2, 27)];

      expect(calculateStreak(days, today: today), 2);
    });

    test('昨日も記録していなければ0日', () {
      final days = [DateTime(2026, 2, 27)];

      expect(calculateStreak(days, today: today), 0);
    });

    test('同じ日の複数記録や時刻つきの日付は1日として数える', () {
      final days = [
        DateTime(2026, 3, 1, 7),
        DateTime(2026, 3, 1, 22),
        DateTime(2026, 2, 28, 12),
      ];

      expect(calculateStreak(days, today: today), 2);
    });

    test('年をまたいで数える', () {
      final days = [DateTime(2026), DateTime(2025, 12, 31)];

      expect(calculateStreak(days, today: DateTime(2026)), 2);
    });
  });
}
