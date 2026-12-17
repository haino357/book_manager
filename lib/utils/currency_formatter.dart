import 'package:book_manager/constants/app_strings.dart';

/// 円の金額を「¥1,980」の形式に整形する
String formatYen(int amount) {
  final digits = amount.abs().toString();
  final buffer = StringBuffer(amount < 0 ? '-' : '')
    ..write(AppStrings.currencySymbol);
  for (var i = 0; i < digits.length; i++) {
    // 末尾から3桁ごとにカンマを入れる
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(digits[i]);
  }
  return buffer.toString();
}
