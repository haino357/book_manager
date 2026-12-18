import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/shelf_entry.dart';
import 'package:flutter_test/flutter_test.dart';

Book _book(
  String id, {
  String? series,
  double? volume,
  ReadingStatus status = ReadingStatus.tsundoku,
  String? coverUrl,
}) {
  return Book(
    id: id,
    title: id,
    author: '',
    status: status,
    createdAt: DateTime(2026),
    seriesTitle: series,
    volumeNumber: volume,
    coverUrl: coverUrl,
  );
}

List<String> _describe(List<ShelfEntry> entries) => [
  for (final entry in entries)
    switch (entry) {
      ShelfBookEntry(:final book) => book.id,
      ShelfSeriesEntry(:final title, :final books) =>
        '$title[${books.map((b) => b.id).join(',')}]',
    },
];

void main() {
  group('buildShelfEntries', () {
    final op1 = _book('op1', series: 'ONE PIECE', volume: 1);
    final op2 = _book('op2', series: 'one piece ', volume: 2);
    final op3 = _book('op3', series: 'ONE PIECE', volume: 3);
    final single = _book('single', series: '単巻シリーズ', volume: 1);
    final kokoro = _book('kokoro');
    final all = [kokoro, op3, single, op1, op2];

    test('オフなら1冊ずつ並べる', () {
      final entries = buildShelfEntries(
        shownBooks: all,
        allBooks: all,
        groupSeries: false,
      );
      expect(_describe(entries), ['kokoro', 'op3', 'single', 'op1', 'op2']);
    });

    test('オンなら同じシリーズを最初に出てきた位置で1枠にまとめ、巻数順にする', () {
      final entries = buildShelfEntries(
        shownBooks: all,
        allBooks: all,
        groupSeries: true,
      );
      // 大文字・小文字・前後の空白が違っても同じシリーズ。1冊だけのシリーズはまとめない
      expect(_describe(entries), [
        'kokoro',
        'ONE PIECE[op1,op2,op3]',
        'single',
      ]);
    });

    test('絞り込みで1冊だけ合っても、シリーズの枠にはシリーズの全ての本を持たせる', () {
      final entries = buildShelfEntries(
        shownBooks: [op2],
        allBooks: all,
        groupSeries: true,
      );
      expect(_describe(entries), ['ONE PIECE[op1,op2,op3]']);
    });

    test('絞り込みに合う巻が無いシリーズは出さない', () {
      final entries = buildShelfEntries(
        shownBooks: [kokoro],
        allBooks: all,
        groupSeries: true,
      );
      expect(_describe(entries), ['kokoro']);
    });
  });

  test('sortSeriesBooks は巻数順、巻数の無い本は後ろでタイトル順', () {
    final sorted = sortSeriesBooks([
      _book('b-no-volume'),
      _book('v10', volume: 10),
      _book('a-no-volume'),
      _book('v2', volume: 2),
      _book('v1.5', volume: 1.5),
    ]);
    expect(sorted.map((b) => b.id), [
      'v1.5',
      'v2',
      'v10',
      'a-no-volume',
      'b-no-volume',
    ]);
  });

  group('ShelfSeriesEntry', () {
    test('読了の冊数と、読了したいちばん大きい巻数', () {
      final series = ShelfSeriesEntry(
        seriesKey: 'x',
        books: [
          _book('1', series: 'X', volume: 1, status: ReadingStatus.completed),
          _book('3', series: 'X', volume: 3, status: ReadingStatus.completed),
          _book('2', series: 'X', volume: 2, status: ReadingStatus.reading),
          _book('4', series: 'X', volume: 4),
        ],
      );
      expect(series.completedCount, 2);
      expect(series.readUpToVolume, 3);
      expect(series.title, 'X');
    });

    test('巻数の入った読了の本が無ければ readUpToVolume は null', () {
      final series = ShelfSeriesEntry(
        seriesKey: 'x',
        books: [
          _book('a', series: 'X', status: ReadingStatus.completed),
          _book('b', series: 'X', volume: 2),
        ],
      );
      expect(series.completedCount, 1);
      expect(series.readUpToVolume, isNull);
    });

    test('表紙は巻数のいちばん小さい、表紙のある本', () {
      final series = ShelfSeriesEntry(
        seriesKey: 'x',
        books: [
          _book('3', series: 'X', volume: 3, coverUrl: 'c3'),
          _book('1', series: 'X', volume: 1),
          _book('2', series: 'X', volume: 2, coverUrl: 'c2'),
        ],
      );
      expect(series.coverBook.id, '2');
    });
  });
}
