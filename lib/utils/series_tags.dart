/// シリーズの本にタグがどれだけ付いているか
enum TagCoverage {
  /// 全ての本に付いている
  all,

  /// 付いている本と付いていない本がある
  some,

  /// どの本にも付いていない
  none,
}

/// タグIDごとに、[bookIds] の本のうち何冊に付いているかを数える
///
/// [tagIdsByBook] は本IDごとの付いているタグID（タグが無い本は入っていなくてよい）。
Map<int, int> countTagsOnBooks(
  Iterable<String> bookIds,
  Map<String, Set<int>> tagIdsByBook,
) {
  final counts = <int, int>{};
  for (final bookId in bookIds.toSet()) {
    for (final tagId in tagIdsByBook[bookId] ?? const <int>{}) {
      counts[tagId] = (counts[tagId] ?? 0) + 1;
    }
  }
  return counts;
}

/// [count] 冊に付いているタグが、[total] 冊のうちどれだけかを3つの状態で返す
TagCoverage tagCoverage(int count, int total) {
  if (count <= 0) {
    return TagCoverage.none;
  }
  return count >= total ? TagCoverage.all : TagCoverage.some;
}

/// タップしたときに、全巻に付ける（true）か外す（false）か
///
/// 全巻に付いているときだけ外し、一部・なしのときは全巻に付ける。
bool nextTagDecision(TagCoverage current) => current != TagCoverage.all;

/// シリーズの全巻に付ける・外すタグ
class SeriesTagChanges {
  const SeriesTagChanges({this.add = const {}, this.remove = const {}});

  /// 全巻に付けるタグID
  final Set<int> add;

  /// 全巻から外すタグID
  final Set<int> remove;

  bool get isEmpty => add.isEmpty && remove.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is SeriesTagChanges &&
      _sameSet(add, other.add) &&
      _sameSet(remove, other.remove);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(add),
    Object.hashAllUnordered(remove),
  );

  @override
  String toString() => 'SeriesTagChanges(add: $add, remove: $remove)';

  static bool _sameSet(Set<int> a, Set<int> b) =>
      a.length == b.length && a.containsAll(b);
}

/// シートで決めたこと（[decisions]: タグID → 全巻に付けるなら true、外すなら false）から、
/// 実際に変わるタグだけを取り出す
///
/// 触らなかったタグは [decisions] に入れない（巻ごとの今の付き方を残す）。
/// すでに全巻に付いているタグを「付ける」、どの巻にも付いていないタグを「外す」としても、
/// 何も変わらないので含めない。
SeriesTagChanges seriesTagChanges({
  required Map<int, int> counts,
  required int total,
  required Map<int, bool> decisions,
}) {
  final add = <int>{};
  final remove = <int>{};
  for (final MapEntry(key: tagId, value: attach) in decisions.entries) {
    final count = counts[tagId] ?? 0;
    if (attach && count < total) {
      add.add(tagId);
    } else if (!attach && count > 0) {
      remove.add(tagId);
    }
  }
  return SeriesTagChanges(add: add, remove: remove);
}
