import 'package:book_manager/models/book.dart';
import 'package:book_manager/utils/stacked_height.dart';
import 'package:flutter_test/flutter_test.dart';

Book _book(
  String id,
  ReadingStatus status, {
  int? totalPages,
  DateTime? completedAt,
}) {
  return Book(
    id: id,
    title: id,
    author: '',
    status: status,
    createdAt: DateTime(2025),
    totalPages: totalPages,
    completedAt: completedAt,
  );
}

void main() {
  group('StackedHeight', () {
    test('総ページ数 × 0.05mm（300ページで 1.5cm）', () {
      final height = StackedHeight.of([
        _book('a', ReadingStatus.completed, totalPages: 300),
      ]);
      expect(height.millimeters, closeTo(15, 1e-9));
    });

    test('総ページ数が未入力の本は数えず、その冊数を別に数える', () {
      final height = StackedHeight.of([
        _book('a', ReadingStatus.completed, totalPages: 200),
        _book('b', ReadingStatus.completed),
        _book('c', ReadingStatus.completed, totalPages: 100),
        _book('d', ReadingStatus.completed),
      ]);
      expect(
        height,
        const StackedHeight(
          totalPages: 300,
          countedBooks: 2,
          missingPagesBooks: 2,
        ),
      );
    });

    test('本が無ければ高さは 0', () {
      expect(StackedHeight.of([]).millimeters, 0);
    });
  });

  group('StackedHeightSummary', () {
    final now = DateTime(2026, 12, 18);

    test('読了・積読・今年読了した分を分けて集計する', () {
      final summary = StackedHeightSummary.of([
        _book(
          'this-year',
          ReadingStatus.completed,
          totalPages: 100,
          completedAt: DateTime(2026, 1, 2),
        ),
        _book(
          'last-year',
          ReadingStatus.completed,
          totalPages: 200,
          completedAt: DateTime(2025, 12, 31, 23, 59),
        ),
        _book('no-date', ReadingStatus.completed, totalPages: 50),
        _book('tsundoku', ReadingStatus.tsundoku, totalPages: 400),
        _book('tsundoku-unknown', ReadingStatus.tsundoku),
        // 読書中・未購入はどれにも入らない
        _book('reading', ReadingStatus.reading, totalPages: 1000),
        _book('wishlist', ReadingStatus.wishlist, totalPages: 1000),
      ], now: now);

      expect(summary.completed.totalPages, 350);
      expect(summary.completed.countedBooks, 3);
      expect(summary.tsundoku.totalPages, 400);
      expect(summary.tsundoku.missingPagesBooks, 1);
      expect(summary.completedThisYear.totalPages, 100);
      expect(summary.completedThisYear.countedBooks, 1);
      expect(summary.isEmpty, isFalse);
    });

    test('読了・積読に総ページ数の入った本が無ければ空', () {
      final summary = StackedHeightSummary.of([
        _book('a', ReadingStatus.completed),
        _book('b', ReadingStatus.reading, totalPages: 300),
      ], now: now);
      expect(summary.isEmpty, isTrue);
    });

    test('積読だけでも空ではない', () {
      final summary = StackedHeightSummary.of([
        _book('a', ReadingStatus.tsundoku, totalPages: 300),
      ], now: now);
      expect(summary.isEmpty, isFalse);
    });
  });

  group('formatHeight', () {
    test('1m 未満は cm（小数1桁）', () {
      expect(formatHeight(0), '0.0cm');
      expect(formatHeight(15), '1.5cm');
      expect(formatHeight(452), '45.2cm');
      expect(formatHeight(999.4), '99.9cm');
    });

    test('丸めて 100cm になるなら m にする', () {
      expect(formatHeight(999.6), '1.00m');
      expect(formatHeight(1000), '1.00m');
    });

    test('1m 以上は m（小数2桁）、1,000m 以上は km（小数1桁）', () {
      expect(formatHeight(1860), '1.86m');
      expect(formatHeight(333000), '333.00m');
      expect(formatHeight(999994), '999.99m');
      expect(formatHeight(999996), '1.0km');
      expect(formatHeight(1200000), '1.2km');
      expect(formatHeight(3776000), '3.8km');
    });
  });

  test('formatTimes は 10 倍未満を小数1桁、それ以上を整数にする', () {
    expect(formatTimes(1), '1.0');
    expect(formatTimes(1.26), '1.3');
    expect(formatTimes(9.94), '9.9');
    expect(formatTimes(12.4), '12');
  });

  group('HeightLandmark', () {
    test('低い順に並んでいる', () {
      final heights = HeightLandmark.values.map((l) => l.millimeters).toList();
      expect(heights, [...heights]..sort());
    });

    test('reachedBy は超えた（同じ高さを含む）うちいちばん高いもの', () {
      expect(HeightLandmark.reachedBy(0), isNull);
      expect(HeightLandmark.reachedBy(14.9), isNull);
      expect(HeightLandmark.reachedBy(15), HeightLandmark.bunkobon);
      expect(HeightLandmark.reachedBy(1699), HeightLandmark.child);
      expect(HeightLandmark.reachedBy(1700), HeightLandmark.adult);
      expect(HeightLandmark.reachedBy(10000000), HeightLandmark.mountFuji);
    });

    test('nextAbove はまだ届いていないうちいちばん低いもの（次の目標）', () {
      expect(HeightLandmark.nextAbove(0), HeightLandmark.bunkobon);
      expect(HeightLandmark.nextAbove(15), HeightLandmark.petBottle);
      expect(HeightLandmark.nextAbove(1699), HeightLandmark.adult);
      expect(HeightLandmark.nextAbove(1700), HeightLandmark.giraffe);
      expect(HeightLandmark.nextAbove(3776000), isNull);
    });

    test('全てに表示名がある', () {
      for (final landmark in HeightLandmark.values) {
        expect(landmark.label, isNotEmpty);
      }
      expect(HeightLandmark.giraffe.label, 'キリン（約5m）');
    });
  });
}
