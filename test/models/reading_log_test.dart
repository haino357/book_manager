import 'package:book_manager/models/reading_log.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ReadingLog', () {
    test('日付の時刻部分は 00:00:00 に正規化される', () {
      final log = ReadingLog(
        id: 1,
        date: DateTime(2026, 3, 15, 21, 30, 10),
        createdAt: DateTime(2026, 3, 15, 21, 30, 10),
      );

      expect(log.date, DateTime(2026, 3, 15));
    });

    test('toMap / fromMap で往復できる', () {
      final log = ReadingLog(
        id: 1,
        date: DateTime(2026, 3, 15),
        bookId: 'book-1',
        createdAt: DateTime(2026, 3, 15, 8),
      );

      final restored = ReadingLog.fromMap(log.toMap());

      expect(restored.id, 1);
      expect(restored.date, DateTime(2026, 3, 15));
      expect(restored.bookId, 'book-1');
      expect(restored.createdAt, DateTime(2026, 3, 15, 8));
    });

    test('copyWith で bookId を変更・維持・クリアできる', () {
      final log = ReadingLog(
        id: 1,
        date: DateTime(2026, 3, 15),
        bookId: 'book-1',
        createdAt: DateTime(2026, 3, 15),
      );

      expect(log.copyWith(bookId: 'book-2').bookId, 'book-2');
      expect(log.copyWith(id: 2).bookId, 'book-1');
      expect(log.copyWith(bookId: null).bookId, isNull);
    });
  });
}
