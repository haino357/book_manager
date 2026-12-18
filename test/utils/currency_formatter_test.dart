import 'package:book_manager/utils/currency_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('3桁ごとにカンマを入れて円記号を付ける', () {
    expect(formatYen(0), '¥0');
    expect(formatYen(980), '¥980');
    expect(formatYen(1980), '¥1,980');
    expect(formatYen(100000), '¥100,000');
    expect(formatYen(1234567), '¥1,234,567');
  });

  test('負の金額は先頭にマイナスを付ける', () {
    expect(formatYen(-1980), '-¥1,980');
  });

  test('formatThousands は3桁ごとにカンマを入れる', () {
    expect(formatThousands(0), '0');
    expect(formatThousands(999), '999');
    expect(formatThousands(12480), '12,480');
    expect(formatThousands(-1000), '-1,000');
  });
}
