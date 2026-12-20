import 'package:book_manager/models/book_sort.dart';
import 'package:book_manager/repositories/tag_repository.dart';

/// 本棚のチップの列に並べるタグの最大数
const shelfTagLimit = 8;

/// 最近使ったタグとして覚えておく最大数
const recentTagLimit = 5;

/// 本棚のチップの列に並べるタグを選ぶ（最大 [limit] 個）
///
/// 並ぶ順:
/// 1. 選んでいるタグ（[selectedTagId]。冊数が0でも入れる）
/// 2. 最近使ったタグ（[recentTagIds] の順。新しい順）
/// 3. 付いている本の多いタグ（同じ冊数なら [tags] の順＝名前順）
///
/// 選んでいるタグ以外の、本が0冊のタグは入れない。
List<TagWithBookCount> pickShelfTags(
  List<TagWithBookCount> tags, {
  int? selectedTagId,
  List<int> recentTagIds = const [],
  int limit = shelfTagLimit,
}) {
  final byId = {for (final entry in tags) entry.tag.id: entry};
  final picked = <TagWithBookCount>[];
  final pickedIds = <int>{};
  void add(TagWithBookCount? entry, {bool allowEmpty = false}) {
    if (entry == null ||
        picked.length >= limit ||
        pickedIds.contains(entry.tag.id) ||
        (!allowEmpty && entry.bookCount == 0)) {
      return;
    }
    picked.add(entry);
    pickedIds.add(entry.tag.id);
  }

  if (selectedTagId != null) {
    add(byId[selectedTagId], allowEmpty: true);
  }
  for (final id in recentTagIds) {
    add(byId[id]);
  }
  // sort は安定なので、同じ冊数のタグは名前順のまま残る
  final byCount = [...tags]..sort((a, b) => b.bookCount.compareTo(a.bookCount));
  for (final entry in byCount) {
    add(entry);
  }
  return picked;
}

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
