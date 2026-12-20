import 'dart:math';

import 'package:book_manager/models/book.dart';

/// 「今日の1冊」の候補（積読の本）
List<Book> todayPickCandidates(List<Book> books) => [
  for (final book in books)
    if (book.status == ReadingStatus.tsundoku) book,
];

/// 積読の本から「今日の1冊」をランダムに選ぶ（積読が無ければ null）
///
/// 「次に読む」に入っている本も、入っていない本も同じ確率で選ぶ（迷ったときに
/// 決めてもらう機能のため。次の1冊が決まっていれば「次に読む」の先頭を読めばよい）。
/// [previousId] は「別の本」を押す前に出していた本。候補が2冊以上あれば、続けて同じ本は選ばない。
Book? pickTodayBook(List<Book> books, Random random, {String? previousId}) {
  final candidates = todayPickCandidates(books);
  final pool = candidates.length > 1
      ? [
          for (final book in candidates)
            if (book.id != previousId) book,
        ]
      : candidates;
  if (pool.isEmpty) {
    return null;
  }
  return pool[random.nextInt(pool.length)];
}
