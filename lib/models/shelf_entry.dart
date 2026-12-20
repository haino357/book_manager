import 'package:book_manager/models/book.dart';

/// 本棚に並べる1枠（1冊の本、またはシリーズ）
sealed class ShelfEntry {
  const ShelfEntry();
}

/// 1冊の本
class ShelfBookEntry extends ShelfEntry {
  const ShelfBookEntry(this.book);

  final Book book;

  @override
  bool operator ==(Object other) =>
      other is ShelfBookEntry && other.book == book;

  @override
  int get hashCode => book.hashCode;
}

/// シリーズ（同じシリーズ名の本をまとめたもの）
class ShelfSeriesEntry extends ShelfEntry {
  ShelfSeriesEntry({required this.seriesKey, required List<Book> books})
    : books = sortSeriesBooks(books);

  /// シリーズのキー（[Book.seriesKey]）
  final String seriesKey;

  /// シリーズの全ての本（巻数順）
  final List<Book> books;

  /// シリーズ名（1巻目の本の書き方を使う）
  String get title => books.first.seriesTitle!.trim();

  /// 表紙に使う本（巻数がいちばん小さく、表紙のある本。どれも無ければ最初の本）
  Book get coverBook => books.firstWhere(
    (b) => b.coverImage != null || b.coverUrl != null,
    orElse: () => books.first,
  );

  /// 読了した本の冊数
  int get completedCount =>
      books.where((b) => b.status == ReadingStatus.completed).length;

  /// 読了した本のうち、いちばん大きい巻数（巻数の入った読了の本が無ければ null）
  double? get readUpToVolume {
    double? max;
    for (final book in books) {
      final volume = book.volumeNumber;
      if (book.status == ReadingStatus.completed &&
          volume != null &&
          (max == null || volume > max)) {
        max = volume;
      }
    }
    return max;
  }

  @override
  bool operator ==(Object other) =>
      other is ShelfSeriesEntry &&
      other.seriesKey == seriesKey &&
      _listEquals(other.books, books);

  @override
  int get hashCode => Object.hash(seriesKey, Object.hashAll(books));
}

/// シリーズの本を巻数順に並べる（巻数の無い本は後ろ。同じならタイトル順）
List<Book> sortSeriesBooks(Iterable<Book> books) {
  return [...books]..sort((a, b) {
    final av = a.volumeNumber;
    final bv = b.volumeNumber;
    if (av != null && bv != null && av != bv) {
      return av.compareTo(bv);
    }
    if ((av == null) != (bv == null)) {
      return av == null ? 1 : -1;
    }
    return a.title.compareTo(b.title);
  });
}

/// 本棚に並べる枠を作る
///
/// [shownBooks] は絞り込み・並び替えをした本、[allBooks] は全ての本。
/// [groupSeries] がオンのとき、同じシリーズの本が全体で2冊以上あれば1枠にまとめる。
/// シリーズの枠は、絞り込みに合う巻があるときだけ、その最初の巻の位置に置く。
/// 枠には絞り込みに関係なくシリーズの全ての本を持たせる（冊数・読了の表示に使う）。
List<ShelfEntry> buildShelfEntries({
  required List<Book> shownBooks,
  required List<Book> allBooks,
  required bool groupSeries,
}) {
  if (!groupSeries) {
    return [for (final book in shownBooks) ShelfBookEntry(book)];
  }
  final booksBySeries = <String, List<Book>>{};
  for (final book in allBooks) {
    final key = book.seriesKey;
    if (key != null) {
      booksBySeries.putIfAbsent(key, () => []).add(book);
    }
  }

  final entries = <ShelfEntry>[];
  final addedSeries = <String>{};
  for (final book in shownBooks) {
    final key = book.seriesKey;
    final seriesBooks = key == null ? null : booksBySeries[key];
    if (key == null || seriesBooks == null || seriesBooks.length < 2) {
      entries.add(ShelfBookEntry(book));
    } else if (addedSeries.add(key)) {
      entries.add(ShelfSeriesEntry(seriesKey: key, books: seriesBooks));
    }
  }
  return entries;
}

bool _listEquals(List<Book> a, List<Book> b) {
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
