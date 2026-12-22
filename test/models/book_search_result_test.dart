import 'package:book_manager/models/book_search_result.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _json({Map<String, dynamic>? saleInfo}) {
  return {
    'volumeInfo': {'title': 'こころ'},
    'saleInfo': ?saleInfo,
  };
}

void main() {
  group('BookSearchResult.publisher', () {
    BookSearchResult parse(String? publisher) =>
        BookSearchResult.fromGoogleBooksJson({
          'volumeInfo': {'title': 'こころ', 'publisher': ?publisher},
        });

    test('出版社があれば取り込む', () {
      expect(parse(' 岩波書店 ').publisher, '岩波書店');
    });

    test('無い・空白だけのときは未入力', () {
      expect(parse(null).publisher, isNull);
      expect(parse(' ').publisher, isNull);
    });
  });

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

  group('BookSearchResult.pageCount', () {
    BookSearchResult parse(Object? pageCount) {
      return BookSearchResult.fromGoogleBooksJson({
        'volumeInfo': {'title': 'こころ', 'pageCount': pageCount},
      });
    }

    test('ページ数があれば総ページ数として取り込む', () {
      expect(parse(326).pageCount, 326);
    });

    test('ページ数が 0 や無いときは未入力', () {
      expect(parse(0).pageCount, isNull);
      expect(parse(null).pageCount, isNull);
    });
  });

  group('BookSearchResult.seriesVolume', () {
    test('seriesInfo の巻数があれば取り込む', () {
      final result = BookSearchResult.fromGoogleBooksJson({
        'volumeInfo': {
          'title': 'ONE PIECE',
          'seriesInfo': {'bookDisplayNumber': '107'},
        },
      });
      expect(result.seriesVolume, 107);
    });

    test('seriesInfo が無い・数でないときは未入力', () {
      expect(
        BookSearchResult.fromGoogleBooksJson(_json()).seriesVolume,
        isNull,
      );
      final result = BookSearchResult.fromGoogleBooksJson({
        'volumeInfo': {
          'title': 'こころ',
          'seriesInfo': {'bookDisplayNumber': '上'},
        },
      });
      expect(result.seriesVolume, isNull);
    });
  });
}
