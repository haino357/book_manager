import 'package:book_manager/utils/series_tags.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('countTagsOnBooks', () {
    test('シリーズの本だけを数え、ほかの本のタグは数えない', () {
      final counts = countTagsOnBooks(
        ['b1', 'b2', 'b3'],
        {
          'b1': {1, 2},
          'b2': {1},
          'other': {1, 3},
        },
      );
      expect(counts, {1: 2, 2: 1});
    });

    test('同じ本が2回あっても1冊と数える', () {
      expect(
        countTagsOnBooks(
          ['b1', 'b1'],
          {
            'b1': {1},
          },
        ),
        {1: 1},
      );
    });
  });

  group('tagCoverage', () {
    test('全巻・一部・なし', () {
      expect(tagCoverage(12, 12), TagCoverage.all);
      expect(tagCoverage(3, 12), TagCoverage.some);
      expect(tagCoverage(0, 12), TagCoverage.none);
    });

    test('本が1冊だけのシリーズは、全巻かなしのどちらか', () {
      expect(tagCoverage(1, 1), TagCoverage.all);
      expect(tagCoverage(0, 1), TagCoverage.none);
    });
  });

  test('タップすると、全巻のときだけ外し、一部・なしなら全巻に付ける', () {
    expect(nextTagDecision(TagCoverage.all), isFalse);
    expect(nextTagDecision(TagCoverage.some), isTrue);
    expect(nextTagDecision(TagCoverage.none), isTrue);
  });

  group('seriesTagChanges', () {
    final counts = {1: 12, 2: 3};

    test('触ったタグだけを、付ける・外すに分ける', () {
      expect(
        seriesTagChanges(
          counts: counts,
          total: 12,
          decisions: {2: true, 1: false, 3: true},
        ),
        const SeriesTagChanges(add: {2, 3}, remove: {1}),
      );
    });

    test('触らなかったタグ（一部のまま）は変えない', () {
      expect(
        seriesTagChanges(counts: counts, total: 12, decisions: {}).isEmpty,
        isTrue,
      );
    });

    test('全巻に付いているのに付ける・どこにも無いのに外すは、何も変わらないので含めない', () {
      expect(
        seriesTagChanges(
          counts: counts,
          total: 12,
          decisions: {1: true, 3: false},
        ).isEmpty,
        isTrue,
      );
    });

    test('一部に付いているタグを外すと、全巻から外す', () {
      expect(
        seriesTagChanges(counts: counts, total: 12, decisions: {2: false}),
        const SeriesTagChanges(remove: {2}),
      );
    });
  });
}
