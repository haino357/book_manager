import 'package:book_manager/utils/tag_filter_order.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
