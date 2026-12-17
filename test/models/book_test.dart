import 'package:book_manager/models/book.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final createdAt = DateTime.fromMillisecondsSinceEpoch(1700000000000);

  Book buildBook({int? rating}) {
    return Book(
      id: 'id-1',
      title: 'タイトル',
      author: '著者',
      status: ReadingStatus.completed,
      createdAt: createdAt,
      rating: rating,
    );
  }

  group('Book.rating', () {
    test('toMap / fromMap で評価が往復する', () {
      final book = buildBook(rating: 4);
      final restored = Book.fromMap(book.toMap());
      expect(book.toMap()['rating'], 4);
      expect(restored.rating, 4);
    });

    test('rating カラムが無い（null）場合は未評価になる', () {
      final map = buildBook().toMap()..remove('rating');
      expect(Book.fromMap(map).rating, isNull);
    });

    test('copyWith で評価を変更・維持・クリアできる', () {
      final book = buildBook(rating: 3);
      expect(book.copyWith(rating: 5).rating, 5);
      expect(book.copyWith(title: '別タイトル').rating, 3);
      expect(book.copyWith(rating: null).rating, isNull);
    });

    test('範囲外の評価は assert で弾かれる', () {
      expect(() => buildBook(rating: 0), throwsAssertionError);
      expect(() => buildBook(rating: 6), throwsAssertionError);
    });
  });
}
