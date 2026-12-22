import 'package:book_manager/models/book.dart';
import 'package:book_manager/utils/first_author.dart';

/// 本棚の並び替えの基準
enum BookSortField {
  /// 登録日
  createdAt,

  /// タイトル
  title,

  /// 著者（共著の本は筆頭著者だけを見る）
  author,

  /// 出版社
  publisher,

  /// 評価
  rating,

  /// 読了日
  completedAt,

  /// 更新日（本の情報・メモ・購入情報・タグ・読書記録を変えた日時）
  updatedAt;

  /// この基準を選んだときの、最初の向き（日付・評価は新しい・高い順、文字は昇順）
  bool get defaultAscending => switch (this) {
    BookSortField.title ||
    BookSortField.author ||
    BookSortField.publisher => true,
    BookSortField.createdAt ||
    BookSortField.rating ||
    BookSortField.completedAt ||
    BookSortField.updatedAt => false,
  };
}

/// 本棚の並び順（基準と向き）
class BookSort {
  const BookSort({required this.field, required this.ascending});

  /// 基準だけを決め、向きはその基準の最初の向きにする
  BookSort.of(this.field) : ascending = field.defaultAscending;

  /// アプリの最初の並び順（更新日の新しい順。最近記録を付けた・変えた本が上に来る）
  static const defaultSort = BookSort(
    field: BookSortField.updatedAt,
    ascending: false,
  );

  final BookSortField field;

  /// 昇順か（日付は古い順、評価は低い順、文字は A→Z・あ→ん）
  final bool ascending;

  /// 並び替えた新しいリストを返す
  ///
  /// 値が無い本（著者・出版社が空、評価なし・読了日なし）は、向きに関係なく最後に置く。
  /// 同じ値の本は、登録日の新しい順に並べる。出版社が同じ本は、その前に
  /// 筆頭著者 → タイトルの昇順で並べる（向きに関係なく、同じ著者の本がまとまるように）。
  List<Book> apply(List<Book> books) {
    final sorted = [...books];
    sorted.sort((a, b) {
      final aKey = _key(a);
      final bKey = _key(b);
      final int result;
      if (aKey == null && bKey == null) {
        result = 0;
      } else if (aKey == null) {
        return 1;
      } else if (bKey == null) {
        return -1;
      } else {
        final compared = aKey.compareTo(bKey);
        result = ascending ? compared : -compared;
      }
      if (result != 0) {
        return result;
      }
      if (field == BookSortField.publisher) {
        final compared = _compareAuthorAndTitle(a, b);
        if (compared != 0) {
          return compared;
        }
      }
      return b.createdAt.compareTo(a.createdAt);
    });
    return sorted;
  }

  /// 筆頭著者 → タイトルの昇順でくらべる（著者が空の本は後ろ）
  static int _compareAuthorAndTitle(Book a, Book b) {
    final aAuthor = _textKey(firstAuthor(a.author));
    final bAuthor = _textKey(firstAuthor(b.author));
    if (aAuthor != bAuthor) {
      if (aAuthor == null) {
        return 1;
      }
      if (bAuthor == null) {
        return -1;
      }
      return aAuthor.compareTo(bAuthor);
    }
    return sortKey(a.title).compareTo(sortKey(b.title));
  }

  /// 文字の項目のキー（空なら null）
  static String? _textKey(String value) {
    final key = sortKey(value);
    return key.isEmpty ? null : key;
  }

  Comparable<Object>? _key(Book book) {
    return switch (field) {
      BookSortField.createdAt => book.createdAt,
      BookSortField.title => sortKey(book.title),
      BookSortField.author => _textKey(firstAuthor(book.author)),
      BookSortField.publisher => _textKey(book.publisher ?? ''),
      BookSortField.rating => book.rating,
      BookSortField.completedAt => book.completedAt,
      BookSortField.updatedAt => book.updatedAt,
    } as Comparable<Object>?;
  }

  /// 文字で並べるときの比べ方をそろえた文字列
  ///
  /// - 大文字・小文字、全角・半角の英数字を同じに扱う
  /// - カタカナはひらがなとして扱う（「アイ」と「あい」を並べる）
  ///
  /// 漢字は読みが分からないため、文字コードの順になる。
  static String sortKey(String value) {
    final buffer = StringBuffer();
    for (final rune in value.trim().runes) {
      var code = rune;
      // 全角の英数字・記号（！〜～）を半角にする
      if (code >= 0xFF01 && code <= 0xFF5E) {
        code -= 0xFEE0;
      }
      // カタカナ（ァ〜ヶ）をひらがなにする
      if (code >= 0x30A1 && code <= 0x30F6) {
        code -= 0x60;
      }
      buffer.writeCharCode(code);
    }
    return buffer.toString().toLowerCase();
  }

  @override
  bool operator ==(Object other) =>
      other is BookSort && other.field == field && other.ascending == ascending;

  @override
  int get hashCode => Object.hash(field, ascending);
}
