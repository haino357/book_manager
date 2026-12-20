import 'package:book_manager/models/tag.dart';
import 'package:book_manager/repositories/tag_repository.dart';
import 'package:book_manager/utils/tag_filter_order.dart';
import 'package:flutter_test/flutter_test.dart';

/// 名前順に並んだタグ（[counts] は ID 1 から順の冊数）
List<TagWithBookCount> _tags(List<(String, int)> counts) => [
  for (final (i, (name, count)) in counts.indexed)
    (
      tag: Tag(id: i + 1, name: name, createdAt: DateTime(2026)),
      bookCount: count,
    ),
];

List<String> _names(List<TagWithBookCount> tags) => [
  for (final entry in tags) entry.tag.name,
];

void main() {
  group('本棚に並べるタグ', () {
    final tags = _tags([
      ('A', 3), // 1
      ('B', 10), // 2
      ('C', 3), // 3
      ('D', 0), // 4
      ('E', 1), // 5
      ('F', 7), // 6
    ]);

    test('冊数の多い順、同じ冊数は名前順。0冊のタグは入らない', () {
      expect(_names(pickShelfTags(tags)), ['B', 'F', 'A', 'C', 'E']);
    });

    test('最近使ったタグ（新しい順）を冊数の多いタグより前に置く', () {
      expect(_names(pickShelfTags(tags, recentTagIds: [5, 3])), [
        'E',
        'C',
        'B',
        'F',
        'A',
      ]);
    });

    test('選んでいるタグは、冊数が0でも最近使っていなくても先頭に来る', () {
      expect(_names(pickShelfTags(tags, selectedTagId: 4, recentTagIds: [5])), [
        'D',
        'E',
        'B',
        'F',
        'A',
        'C',
      ]);
      // 最近使ったタグに入っていても、重ねて出さない
      expect(
        _names(pickShelfTags(tags, selectedTagId: 5, recentTagIds: [5, 1])),
        ['E', 'A', 'B', 'F', 'C'],
      );
    });

    test('最大数で切れる（選んでいるタグも数に入る）', () {
      expect(_names(pickShelfTags(tags, selectedTagId: 4, limit: 3)), [
        'D',
        'B',
        'F',
      ]);
    });

    test('最近使ったタグに0冊のタグや無いタグがあっても入れない', () {
      expect(_names(pickShelfTags(tags, recentTagIds: [99, 4], limit: 2)), [
        'B',
        'F',
      ]);
    });

    test('タグが無ければ空', () {
      expect(pickShelfTags(const []), isEmpty);
    });
  });

  group('タグの検索', () {
    test('大文字・小文字、全角・半角、カタカナ・ひらがなを同じに扱う', () {
      expect(tagMatchesQuery('Flutter', 'flu'), isTrue);
      expect(tagMatchesQuery('ＡＩ入門', 'ai'), isTrue);
      expect(tagMatchesQuery('AI', 'ＡＩ'), isTrue);
      expect(tagMatchesQuery('ミステリー', 'みすて'), isTrue);
      expect(tagMatchesQuery('ほんやく', 'ホン'), isTrue);
    });

    test('含まなければ一致しない', () {
      expect(tagMatchesQuery('小説', '漫画'), isFalse);
    });

    test('空の入力・空白だけなら全て一致する', () {
      expect(tagMatchesQuery('小説', ''), isTrue);
      expect(tagMatchesQuery('小説', '  '), isTrue);
    });
  });
}
