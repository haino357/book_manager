import 'package:book_manager/models/book_sort.dart';

/// 最近使ったタグとして覚えておく最大数
const recentTagLimit = 5;

/// タグ名 [name] が検索の文字 [query] を含むか
///
/// 大文字・小文字、全角・半角、カタカナ・ひらがなを同じに扱う（[BookSort.sortKey]）。
/// 空の入力（空白だけを含む）なら、全てのタグが一致する。
bool tagMatchesQuery(String name, String query) {
  final key = BookSort.sortKey(query);
  if (key.isEmpty) {
    return true;
  }
  return BookSort.sortKey(name).contains(key);
}
