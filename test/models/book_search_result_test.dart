import 'package:book_manager/models/book_search_result.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _json({Map<String, dynamic>? saleInfo}) {
  return {
    'volumeInfo': {'title': 'こころ'},
    'saleInfo': ?saleInfo,
  };
}

void main() {
  group('BookSearchResult.price', () {
    test('円の定価があれば価格として取り込む', () {
      final result = BookSearchResult.fromGoogleBooksJson(
        _json(
          saleInfo: {
            'listPrice': {'amount': 1980.0, 'currencyCode': 'JPY'},
          },
        ),
      );

      expect(result.price, 1980);
    });

    test('円以外の通貨は取り込まない', () {
      final result = BookSearchResult.fromGoogleBooksJson(
        _json(
          saleInfo: {
            'listPrice': {'amount': 12.99, 'currencyCode': 'USD'},
          },
        ),
      );

      expect(result.price, isNull);
    });

    test('販売情報や定価がなければ未入力', () {
      expect(BookSearchResult.fromGoogleBooksJson(_json()).price, isNull);
      expect(
        BookSearchResult.fromGoogleBooksJson(
          _json(saleInfo: {'saleability': 'NOT_FOR_SALE'}),
        ).price,
        isNull,
      );
    });
  });
}
