import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/book_sort.dart';
import 'package:flutter_test/flutter_test.dart';

Book _book(
  String title, {
  String author = '',
  int day = 1,
  int? rating,
  DateTime? completedAt,
}) {
  return Book(
    id: title,
    title: title,
    author: author,
    status: ReadingStatus.tsundoku,
    createdAt: DateTime(2026, 1, day),
    rating: rating,
    completedAt: completedAt,
  );
}

List<String> _titles(BookSort sort, List<Book> books) =>
    sort.apply(books).map((b) => b.title).toList();

void main() {
  final books = [
    _book('b', author: 'さとう', day: 2, rating: 3),
    _book('C', day: 3),
    _book('a', author: 'Aoki', rating: 5, completedAt: DateTime(2026, 3)),
    _book(
      'd',
      author: 'いとう',
      day: 4,
      rating: 3,
      completedAt: DateTime(2026, 2),
    ),
  ];

  test('最初の並び順は登録日の新しい順', () {
    expect(_titles(BookSort.defaultSort, books), ['d', 'C', 'b', 'a']);
  });

  test('登録日の古い順', () {
    expect(
      _titles(
        const BookSort(field: BookSortField.createdAt, ascending: true),
        books,
      ),
      ['a', 'b', 'C', 'd'],
    );
  });

  test('タイトル順は大文字・小文字を区別しない', () {
    expect(_titles(BookSort.of(BookSortField.title), books), [
      'a',
      'b',
      'C',
      'd',
    ]);
    expect(
      _titles(
        const BookSort(field: BookSortField.title, ascending: false),
        books,
      ),
      ['d', 'C', 'b', 'a'],
    );
  });

  test('著者順: 著者が空の本は、向きに関係なく最後', () {
    expect(_titles(BookSort.of(BookSortField.author), books), [
      'a',
      'd',
      'b',
      'C',
    ]);
    expect(
      _titles(
        const BookSort(field: BookSortField.author, ascending: false),
        books,
      ),
      ['b', 'd', 'a', 'C'],
    );
  });

  test('評価順: 高い順が最初。同じ評価は登録日の新しい順、評価なしは最後', () {
    expect(_titles(BookSort.of(BookSortField.rating), books), [
      'a',
      'd',
      'b',
      'C',
    ]);
    expect(
      _titles(
        const BookSort(field: BookSortField.rating, ascending: true),
        books,
      ),
      ['d', 'b', 'a', 'C'],
    );
  });

  test('読了日順: 新しい順が最初。読了日なしは最後', () {
    expect(_titles(BookSort.of(BookSortField.completedAt), books), [
      'a',
      'd',
      'C',
      'b',
    ]);
  });

  test('元のリストは変えない', () {
    final original = [...books];
    BookSort.of(BookSortField.title).apply(books);
    expect(books, original);
  });

  test('基準ごとの最初の向き', () {
    expect(BookSortField.title.defaultAscending, isTrue);
    expect(BookSortField.author.defaultAscending, isTrue);
    expect(BookSortField.createdAt.defaultAscending, isFalse);
    expect(BookSortField.rating.defaultAscending, isFalse);
    expect(BookSortField.completedAt.defaultAscending, isFalse);
  });

  group('sortKey', () {
    test('全角の英数字を半角に、カタカナをひらがなにし、小文字にそろえる', () {
      expect(BookSort.sortKey('ＡＢｃ１２３'), 'abc123');
      expect(BookSort.sortKey('ハリー・ポッター'), 'はりー・ぽったー');
      expect(BookSort.sortKey('  Dart  '), 'dart');
    });

    test('カタカナとひらがなの本が、混ざって五十音順に並ぶ', () {
      final kana = [_book('うみ'), _book('イカ'), _book('あめ')];
      expect(_titles(BookSort.of(BookSortField.title), kana), [
        'あめ',
        'イカ',
        'うみ',
      ]);
    });
  });
}
