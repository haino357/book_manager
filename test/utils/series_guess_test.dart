import 'package:book_manager/utils/series_guess.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('guessSeries', () {
    for (final (title, series, volume) in [
      ('進撃の巨人(34)', '進撃の巨人', 34.0),
      ('薬屋のひとりごと（3）', '薬屋のひとりごと', 3.0),
      ('ONE PIECE 107', 'ONE PIECE', 107.0),
      ('薬屋のひとりごと 3', '薬屋のひとりごと', 3.0),
      ('薬屋のひとりごと　３', '薬屋のひとりごと', 3.0),
      ('葬送のフリーレン 第3巻', '葬送のフリーレン', 3.0),
      ('ダンジョン飯 7巻', 'ダンジョン飯', 7.0),
      ('ダンジョン飯７巻', 'ダンジョン飯', 7.0),
      ('鋼の錬金術師 Vol.3', '鋼の錬金術師', 3.0),
      ('Clean Code, volume 2', 'Clean Code', 2.0),
      ('ONE PIECE 107 (ジャンプコミックス)', 'ONE PIECE', 107.0),
      ('進撃の巨人(34) (講談社コミックス)', '進撃の巨人', 34.0),
      ('とある魔術の禁書目録 22.5', 'とある魔術の禁書目録', 22.5),
      ('ソードアート・オンライン - 1', 'ソードアート・オンライン', 1.0),
    ]) {
      test('「$title」→ $series / $volume', () {
        expect(guessSeries(title), (seriesTitle: series, volumeNumber: volume));
      });
    }

    for (final title in [
      'こころ',
      '1984',
      '1Q84',
      '会社四季報 2024',
      '(3)',
      '7つの習慣',
      '坊っちゃん (新潮文庫)',
      '',
    ]) {
      test('「$title」は推測しない', () {
        expect(guessSeries(title), isNull);
      });
    }
  });

  test('formatVolumeNumber は整数を「3」、小数を「1.5」にする', () {
    expect(formatVolumeNumber(3), '3');
    expect(formatVolumeNumber(1.5), '1.5');
    expect(formatVolumeNumber(0), '0');
  });

  group('parseVolumeInput', () {
    test('空なら null、数（全角を含む）なら数にする', () {
      expect(parseVolumeInput(''), isNull);
      expect(parseVolumeInput('  '), isNull);
      expect(parseVolumeInput('3'), 3);
      expect(parseVolumeInput('１．５'), 1.5);
    });

    test('数でない・負の数は FormatException', () {
      expect(() => parseVolumeInput('abc'), throwsFormatException);
      expect(() => parseVolumeInput('-1'), throwsFormatException);
    });
  });
}
