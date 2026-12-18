/// バーコードを読み取った結果
sealed class BarcodeScanResult {
  const BarcodeScanResult();
}

/// ISBN（978 / 979 から始まる13桁）を読み取った
class IsbnScanned extends BarcodeScanResult {
  const IsbnScanned(this.isbn);

  final String isbn;
}

/// バーコードは読めたが ISBN ではなかった
///
/// 日本の本の裏表紙には2段のバーコードがあり、下の段（192 から始まる、分類と価格）を
/// 読むとここになる。上の段を写すよう案内する。
class NotIsbnScanned extends BarcodeScanResult {
  const NotIsbnScanned();
}

/// 読み取ったバーコードの値から ISBN を探す
///
/// ISBN が1つでもあればそれを返す。ISBN ではない値だけなら [NotIsbnScanned]、
/// 値が無ければ null。
BarcodeScanResult? scanResultFromBarcodes(Iterable<String?> rawValues) {
  var sawOther = false;
  for (final raw in rawValues) {
    if (raw == null || raw.trim().isEmpty) {
      continue;
    }
    final isbn = isbnFromBarcode(raw);
    if (isbn != null) {
      return IsbnScanned(isbn);
    }
    sawOther = true;
  }
  return sawOther ? const NotIsbnScanned() : null;
}

/// バーコードの値が ISBN-13 なら、数字13桁の ISBN を返す（違えば null）
///
/// 978 / 979 から始まり、チェックディジットが合うものだけを ISBN とみなす。
String? isbnFromBarcode(String raw) {
  final digits = raw.replaceAll(RegExp(r'[\s-]'), '');
  if (!RegExp(r'^97[89]\d{10}$').hasMatch(digits)) {
    return null;
  }
  return isValidIsbn13(digits) ? digits : null;
}

/// ISBN-13（EAN-13）のチェックディジットが合っているか
bool isValidIsbn13(String digits) {
  if (!RegExp(r'^\d{13}$').hasMatch(digits)) {
    return false;
  }
  var sum = 0;
  for (var i = 0; i < 12; i++) {
    final digit = digits.codeUnitAt(i) - 48;
    sum += i.isEven ? digit : digit * 3;
  }
  final check = (10 - sum % 10) % 10;
  return check == digits.codeUnitAt(12) - 48;
}
