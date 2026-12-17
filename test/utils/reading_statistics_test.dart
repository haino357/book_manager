import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_history.dart';
import 'package:book_manager/utils/reading_statistics.dart';
import 'package:flutter_test/flutter_test.dart';

Book _book({
  required String id,
  required ReadingStatus status,
  DateTime? completedAt,
}) {
  return Book(
    id: id,
    title: id,
    author: '',
    status: status,
    createdAt: DateTime(2026),
    completedAt: completedAt,
  );
}

void main() {
  group('collectCompletionDates', () {
    test('読了ステータスの本と読書履歴の読了日を集める', () {
      final dates = collectCompletionDates(
        books: [
          _book(
            id: 'a',
            status: ReadingStatus.completed,
            completedAt: DateTime(2026, 3),
          ),
          // 再読中の本（現在の読了日は数えない）
          _book(id: 'b', status: ReadingStatus.reading),
          _book(id: 'c', status: ReadingStatus.wishlist),
        ],
        histories: [
          ReadingHistory(id: 1, bookId: 'b', completedAt: DateTime(2025, 7)),
          // 読了日のない履歴は数えない
          const ReadingHistory(id: 2, bookId: 'b'),
        ],
      );

      expect(dates, [DateTime(2026, 3), DateTime(2025, 7)]);
    });

    test('読了以外のステータスに残った読了日は数えない', () {
      final dates = collectCompletionDates(
        books: [
          _book(
            id: 'a',
            status: ReadingStatus.reading,
            completedAt: DateTime(2026, 3),
          ),
        ],
        histories: const [],
      );

      expect(dates, isEmpty);
    });
  });

  group('countMonthlyCompletions', () {
    test('直近12か月を古い順に並べ、年をまたいで集計する', () {
      final counts = countMonthlyCompletions([
        DateTime(2026, 3, 10),
        DateTime(2026, 3, 31, 23, 59),
        DateTime(2025, 4),
        DateTime(2025, 12, 15),
        // 範囲外
        DateTime(2025, 3, 31),
        DateTime(2026, 4),
      ], now: DateTime(2026, 3, 15));

      expect(counts, hasLength(12));
      expect(
        counts.first,
        CompletionCount(period: DateTime(2025, 4), count: 1),
      );
      expect(counts[8], CompletionCount(period: DateTime(2025, 12), count: 1));
      expect(counts.last, CompletionCount(period: DateTime(2026, 3), count: 2));
      expect(counts.fold(0, (sum, c) => sum + c.count), 4);
    });

    test('読了がなければ全て0冊', () {
      final counts = countMonthlyCompletions([], now: DateTime(2026));

      expect(counts.first.period, DateTime(2025, 2));
      expect(counts.last.period, DateTime(2026));
      expect(counts.every((c) => c.count == 0), isTrue);
    });
  });

  group('countYearlyCompletions', () {
    test('データが少なくても最低5年分を表示する', () {
      final counts = countYearlyCompletions([
        DateTime(2026),
        DateTime(2026, 12, 31),
        DateTime(2024, 6),
      ], now: DateTime(2026, 6));

      expect(counts.map((c) => c.period.year), [2022, 2023, 2024, 2025, 2026]);
      expect(counts.map((c) => c.count), [0, 0, 1, 0, 2]);
    });

    test('最初に読了した年から今年までを表示する', () {
      final counts = countYearlyCompletions([
        DateTime(2019),
      ], now: DateTime(2026, 6));

      expect(counts.first, CompletionCount(period: DateTime(2019), count: 1));
      expect(counts.last.period, DateTime(2026));
      expect(counts, hasLength(8));
    });

    test('最大10年分に制限する', () {
      final counts = countYearlyCompletions([
        DateTime(2000),
        DateTime(2017),
      ], now: DateTime(2026, 6));

      expect(counts, hasLength(10));
      expect(counts.first, CompletionCount(period: DateTime(2017), count: 1));
    });
  });
}
