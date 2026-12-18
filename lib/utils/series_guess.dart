/// タイトルから推測したシリーズ名と巻数
typedef SeriesGuess = ({String seriesTitle, double volumeNumber});

/// 巻数として扱う上限（「会社四季報 2024」の年などを巻数にしない）
const _maxVolume = 999;

/// 数字（小数を含む）。全角数字は先に半角にしておく
const _number = r'(\d{1,3}(?:\.\d+)?)';

/// 末尾の巻数の書き方（上から順に試す）
final _volumePatterns = [
  // 進撃の巨人(34)、薬屋のひとりごと（3）
  RegExp('^(.+?)\\s*[（(]\\s*$_number\\s*[)）]\$'),
  // 葬送のフリーレン 第3巻、ダンジョン飯 7巻
  RegExp('^(.+?)\\s*第?\\s*$_number\\s*巻\$'),
  // 鋼の錬金術師 Vol.3、Volume 2
  RegExp(
    '^(.+?)[\\s,，:：]*(?:vol|volume)\\.?\\s*$_number\$',
    caseSensitive: false,
  ),
  // ONE PIECE 107、薬屋のひとりごと 3（空白で区切った末尾の数字）
  RegExp('^(.+?)[\\s　]+$_number\$'),
];

/// 末尾のレーベル名（例: 「(ジャンプコミックス)」）。数字だけの括弧は巻数なので含めない
final _trailingLabel = RegExp(r'\s*[（(][^()（）]*[^\d.()（）\s][^()（）]*[)）]$');

/// シリーズ名の末尾に残った区切り記号
final _trailingSeparators = RegExp(r'[\s　・:：,，\-‐－—~〜]+$');

/// タイトルからシリーズ名と巻数を推測する（推測できなければ null）
///
/// 末尾に巻数らしい数字があるときだけ推測する。推測は外れることがあるので、
/// 入力欄に入れてユーザーが直せるようにして使う。
SeriesGuess? guessSeries(String title) {
  var text = _toHalfWidthDigits(title.trim());
  // レーベル名を外してから巻数を探す（「ONE PIECE 107 (ジャンプコミックス)」）
  text = text.replaceFirst(_trailingLabel, '').trim();

  for (final pattern in _volumePatterns) {
    final match = pattern.firstMatch(text);
    if (match == null) {
      continue;
    }
    final seriesTitle = match.group(1)!.replaceFirst(_trailingSeparators, '');
    final volume = double.parse(match.group(2)!);
    if (seriesTitle.isEmpty ||
        RegExp(r'^\d+$').hasMatch(seriesTitle) ||
        volume > _maxVolume) {
      return null;
    }
    return (seriesTitle: seriesTitle, volumeNumber: volume);
  }
  return null;
}

/// 全角数字・全角ピリオドを半角にする
String _toHalfWidthDigits(String text) {
  return text.replaceAllMapped(RegExp('[０-９．]'), (match) {
    final char = match.group(0)!;
    return char == '．'
        ? '.'
        : String.fromCharCode(char.codeUnitAt(0) - '０'.codeUnitAt(0) + 48);
  });
}

/// 巻数を表示用にする（整数なら「3」、小数なら「1.5」）
String formatVolumeNumber(double volume) {
  return volume == volume.roundToDouble()
      ? volume.toInt().toString()
      : volume.toString();
}

/// 巻数の入力を数にする（空なら null。数でなければ FormatException）
double? parseVolumeInput(String input) {
  final text = _toHalfWidthDigits(input.trim());
  if (text.isEmpty) {
    return null;
  }
  final value = double.parse(text);
  if (value < 0 || value.isNaN || value.isInfinite) {
    throw FormatException('巻数が範囲外: $input');
  }
  return value;
}
