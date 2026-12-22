import 'package:book_manager/utils/first_author.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('firstAuthor', () {
    for (final separator in [', ', ',', '，', '、', '/', ' / ', '／']) {
      test('「$separator」で区切った著者の最初の1人を取り出す', () {
        expect(firstAuthor('夏目漱石$separator森鴎外'), '夏目漱石');
      });
    }

    test('「・」は名前の一部として残す', () {
      expect(firstAuthor('J・K・ローリング, 松岡佑子'), 'J・K・ローリング');
    });

    test('1人だけならそのまま（前後の空白は除く）', () {
      expect(firstAuthor('  夏目 漱石 '), '夏目 漱石');
    });

    test('空・空白だけ・区切りだけなら空文字', () {
      expect(firstAuthor(''), '');
      expect(firstAuthor('  '), '');
      expect(firstAuthor(' 、 '), '');
    });

    test('先頭が区切りなら、次の名前を使う', () {
      expect(firstAuthor('、夏目漱石'), '夏目漱石');
    });
  });
}
