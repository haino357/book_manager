import 'package:book_manager/utils/isbn_barcode.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isbnFromBarcode', () {
    test('978 / 979 から始まり、チェックディジットが合えば ISBN', () {
      expect(isbnFromBarcode('9784101010137'), '9784101010137');
      expect(isbnFromBarcode('9791032305690'), '9791032305690');
    });

    test('空白やハイフンは取り除く', () {
      expect(isbnFromBarcode(' 978-4-10-101013-7 '), '9784101010137');
    });

    test('チェックディジットが合わなければ ISBN ではない（読み違い）', () {
      expect(isbnFromBarcode('9784101010138'), isNull);
    });

    test('日本の本の下の段（192 から始まる分類と価格）や、ほかの商品は ISBN ではない', () {
      expect(isbnFromBarcode('1920193006005'), isNull);
      expect(isbnFromBarcode('4901234567894'), isNull);
    });

    test('桁が足りない・多い・数字以外は ISBN ではない', () {
      expect(isbnFromBarcode('978410101013'), isNull);
      expect(isbnFromBarcode('97841010101370'), isNull);
      expect(isbnFromBarcode('978410101013X'), isNull);
    });
  });

  group('scanResultFromBarcodes', () {
    test('ISBN があればそれを返す（一緒に写った下の段は無視する）', () {
      final result = scanResultFromBarcodes(['1920193006005', '9784101010137']);
      expect(result, isA<IsbnScanned>());
      expect((result! as IsbnScanned).isbn, '9784101010137');
    });

    test('ISBN ではないバーコードだけなら NotIsbnScanned', () {
      expect(scanResultFromBarcodes(['1920193006005']), isA<NotIsbnScanned>());
    });

    test('値が無ければ null', () {
      expect(scanResultFromBarcodes([null, '  ']), isNull);
      expect(scanResultFromBarcodes([]), isNull);
    });
  });
}
