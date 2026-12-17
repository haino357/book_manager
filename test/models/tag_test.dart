import 'package:book_manager/models/tag.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('toMap と fromMap で同じタグに戻る', () {
    final tag = Tag(id: 1, name: '技術書', createdAt: DateTime(2026, 1, 2, 3, 4));

    expect(Tag.fromMap(tag.toMap()), tag);
  });

  test('タグ名の前後の空白を除き、連続する空白を1つにする', () {
    expect(Tag.normalizeName('  海外 　 SF  '), '海外 SF');
    expect(Tag.normalizeName('   '), '');
  });
}
