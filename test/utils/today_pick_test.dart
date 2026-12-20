import 'dart:math';

import 'package:book_manager/models/book.dart';
import 'package:book_manager/utils/today_pick.dart';
import 'package:flutter_test/flutter_test.dart';

Book _book(String id, ReadingStatus status, {int? nextOrder}) => Book(
  id: id,
  title: id,
  author: '',
  status: status,
  createdAt: DateTime(2026),
  nextOrder: nextOrder,
);

/// いつも決まった番号を返す乱数
class _FixedRandom implements Random {
  _FixedRandom(this.value);
  final int value;

  @override
  int nextInt(int max) => value % max;

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0;
}

void main() {
  final books = [
    _book('未購入', ReadingStatus.wishlist),
    _book('積読A', ReadingStatus.tsundoku),
    _book('読書中', ReadingStatus.reading),
    _book('積読B', ReadingStatus.tsundoku, nextOrder: 1),
    _book('読了', ReadingStatus.completed),
    _book('積読C', ReadingStatus.tsundoku),
  ];

  test('候補は積読の本だけ（次に読むに入っているかは問わない）', () {
    expect(
      [for (final b in todayPickCandidates(books)) b.id],
      ['積読A', '積読B', '積読C'],
    );
  });

  test('乱数で候補から1冊を選ぶ', () {
    expect(pickTodayBook(books, _FixedRandom(0))!.id, '積読A');
    expect(pickTodayBook(books, _FixedRandom(2))!.id, '積読C');
  });

  test('「別の本」では、候補が2冊以上なら直前の本を選ばない', () {
    for (var i = 0; i < 6; i++) {
      final picked = pickTodayBook(books, _FixedRandom(i), previousId: '積読B');
      expect(picked!.id, isNot('積読B'));
    }
  });

  test('候補が1冊なら、直前の本でもその本を選ぶ', () {
    final one = [_book('積読', ReadingStatus.tsundoku)];
    expect(pickTodayBook(one, Random(1), previousId: '積読')!.id, '積読');
  });

  test('積読が無ければ null', () {
    expect(
      pickTodayBook([_book('読了', ReadingStatus.completed)], Random(1)),
      isNull,
    );
  });
}
