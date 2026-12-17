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

  group('Book.price', () {
    test('toMap / fromMap で価格が往復する', () {
      final book = buildBook().copyWith(price: 1980);
      expect(book.toMap()['price'], 1980);
      expect(Book.fromMap(book.toMap()).price, 1980);
    });

    test('price カラムが無い（null）場合は未入力になる', () {
      final map = buildBook().toMap()..remove('price');
      expect(Book.fromMap(map).price, isNull);
    });

    test('copyWith で価格を変更・維持・クリアできる', () {
      final book = buildBook().copyWith(price: 1000);
      expect(book.copyWith(price: 0).price, 0);
      expect(book.copyWith(title: '別タイトル').price, 1000);
      expect(book.copyWith(price: null).price, isNull);
    });

    test('負の価格は assert で弾かれる', () {
      expect(() => buildBook().copyWith(price: -1), throwsAssertionError);
    });
  });

  group('ReadingStatus', () {
    test('既存ステータスのDB値は変えず、積読は 3 を使う', () {
      expect(ReadingStatus.wishlist.value, 0);
      expect(ReadingStatus.reading.value, 1);
      expect(ReadingStatus.completed.value, 2);
      expect(ReadingStatus.tsundoku.value, 3);
    });

    test('全てのステータスが DB 値から復元できる', () {
      for (final status in ReadingStatus.values) {
        expect(ReadingStatusExtension.fromValue(status.value), status);
      }
    });

    test('未購入 → 積読 → 読書中 → 読了 の順に並ぶ', () {
      expect(ReadingStatus.values.map((s) => s.displayName), [
        '未購入',
        '積読',
        '読書中',
        '読了',
      ]);
    });

    test('未購入・積読は読み始めていない扱い', () {
      expect(ReadingStatus.wishlist.isNotStarted, isTrue);
      expect(ReadingStatus.tsundoku.isNotStarted, isTrue);
      expect(ReadingStatus.reading.isNotStarted, isFalse);
      expect(ReadingStatus.completed.isNotStarted, isFalse);
    });
  });

  group('Book.isFavorite', () {
    test('既定はお気に入りでない', () {
      expect(buildBook().isFavorite, isFalse);
      expect(buildBook().toMap()['is_favorite'], 0);
    });

    test('toMap / fromMap でお気に入りが往復する', () {
      final book = buildBook().copyWith(isFavorite: true);
      expect(book.toMap()['is_favorite'], 1);
      expect(Book.fromMap(book.toMap()).isFavorite, isTrue);
    });

    test('is_favorite カラムが無い場合はお気に入りでない', () {
      final map = buildBook().toMap()..remove('is_favorite');
      expect(Book.fromMap(map).isFavorite, isFalse);
    });

    test('copyWith で切り替え・維持できる', () {
      final book = buildBook().copyWith(isFavorite: true);
      expect(book.copyWith(isFavorite: false).isFavorite, isFalse);
      expect(book.copyWith(title: '別タイトル').isFavorite, isTrue);
    });
  });
}
