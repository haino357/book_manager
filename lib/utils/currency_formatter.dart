import 'package:book_manager/constants/app_strings.dart';

/// 円の金額を「¥1,980」の形式に整形する
String formatYen(int amount) {
  final sign = amount < 0 ? '-' : '';
  return '$sign${AppStrings.currencySymbol}${formatThousands(amount.abs())}';
}

/// 整数を3桁ごとのカンマ区切りにする（例: 12480 → 「12,480」）
String formatThousands(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    // 末尾から3桁ごとにカンマを入れる
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(digits[i]);
  }
  return buffer.toString();
}
