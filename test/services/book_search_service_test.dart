import 'dart:convert';

import 'package:book_manager/services/book_search_service.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('BookSearchService.buildQuery', () {
    test('13桁の数字はISBN検索になる', () {
      expect(
        BookSearchService.buildQuery('9784101001616'),
        'isbn:9784101001616',
      );
    });

    test('ハイフン・空白付きのISBNもISBN検索になる', () {
      expect(
        BookSearchService.buildQuery('978-4-10-100161-6'),
        'isbn:9784101001616',
      );
      expect(BookSearchService.buildQuery('4 10 100161 X'), 'isbn:410100161X');
    });

    test('末尾がxのISBN-10は大文字に揃える', () {
      expect(BookSearchService.buildQuery('410100161x'), 'isbn:410100161X');
    });

    test('ISBNでない入力はキーワード検索になる', () {
      expect(BookSearchService.buildQuery('ノルウェイの森'), 'ノルウェイの森');
      expect(BookSearchService.buildQuery('村上 春樹'), '村上 春樹');
      expect(BookSearchService.buildQuery('12345'), '12345');
    });
  });

  group('BookSearchService.search', () {
    test('APIキーがあればリクエストに付ける', () async {
      late Uri requested;
      final service = BookSearchService(
        apiKey: 'test-key',
        client: MockClient((request) async {
          requested = request.url;
          return http.Response('{}', 200);
        }),
      );

      await service.search('ノルウェイの森');

      expect(requested.queryParameters['key'], 'test-key');
      expect(requested.queryParameters['q'], 'ノルウェイの森');
    });

    test('APIキーが空ならリクエストに付けない', () async {
      late Uri requested;
      final service = BookSearchService(
        apiKey: '',
        client: MockClient((request) async {
          requested = request.url;
          return http.Response('{}', 200);
        }),
      );

      await service.search('flutter');

      expect(requested.queryParameters.containsKey('key'), isFalse);
    });

    test('検索結果を変換して返す', () async {
      final service = BookSearchService(
        apiKey: '',
        client: MockClient((request) async {
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'volumeInfo': {
                    'title': 'テストの本',
                    'authors': ['著者A', '著者B'],
                    'industryIdentifiers': [
                      {'type': 'ISBN_13', 'identifier': '9784101001616'},
                    ],
                  },
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      final results = await service.search('テスト');

      expect(results, hasLength(1));
      expect(results.first.title, 'テストの本');
      expect(results.first.authors, '著者A, 著者B');
      expect(results.first.isbn, '9784101001616');
    });

    test('結果がなければ空のリストを返す', () async {
      final service = BookSearchService(
        apiKey: '',
        client: MockClient((request) async => http.Response('{}', 200)),
      );

      expect(await service.search('存在しない本'), isEmpty);
    });

    test('空の入力ではリクエストしない', () async {
      var called = false;
      final service = BookSearchService(
        apiKey: '',
        client: MockClient((request) async {
          called = true;
          return http.Response('{}', 200);
        }),
      );

      expect(await service.search('   '), isEmpty);
      expect(called, isFalse);
    });

    test('429のときは回数上限のメッセージで失敗する', () async {
      final service = BookSearchService(
        apiKey: '',
        client: MockClient((request) async => http.Response('', 429)),
      );

      await expectLater(
        service.search('flutter'),
        throwsA(
          isA<BookSearchException>()
              .having((e) => e.statusCode, 'statusCode', 429)
              .having((e) => e.message, 'message', contains('上限')),
        ),
      );
    });

    test('通信エラーのときはネットワークのメッセージで失敗する', () async {
      final service = BookSearchService(
        apiKey: '',
        client: MockClient((request) async {
          throw http.ClientException('connection failed');
        }),
      );

      await expectLater(
        service.search('flutter'),
        throwsA(
          isA<BookSearchException>()
              .having((e) => e.statusCode, 'statusCode', isNull)
              .having((e) => e.message, 'message', contains('通信')),
        ),
      );
    });
  });

  group('ログ', () {
    late List<LogRecord> records;

    setUp(() {
      records = [];
      AppLogger.minLevel = LogLevel.debug;
      AppLogger.output = records.add;
    });

    tearDown(AppLogger.resetForTest);

    test('API キーと検索した言葉はログに書かない', () async {
      final service = BookSearchService(
        apiKey: 'secret-key-123',
        client: MockClient((request) async => http.Response('{}', 200)),
      );

      await service.search('ひみつの本');

      expect(records, isNotEmpty);
      for (final record in records) {
        expect(record.format(), isNot(contains('secret-key-123')));
        expect(record.format(), isNot(contains('ひみつの本')));
      }
    });

    test('エラーの応答と通信の失敗を warning で残す', () async {
      final failing = BookSearchService(
        apiKey: 'secret-key-123',
        client: MockClient((request) async => http.Response('', 429)),
      );
      await expectLater(
        failing.search('本'),
        throwsA(isA<BookSearchException>()),
      );
      expect(
        records.where((r) => r.level == LogLevel.warning).single.message,
        contains('HTTP 429'),
      );

      final offline = BookSearchService(
        apiKey: 'secret-key-123',
        client: MockClient((request) async {
          throw http.ClientException('offline');
        }),
      );
      await expectLater(
        offline.search('本'),
        throwsA(isA<BookSearchException>()),
      );
      final networkLog = records.lastWhere((r) => r.level == LogLevel.warning);
      expect(networkLog.error, isA<http.ClientException>());
      expect(networkLog.stackTrace, isNotNull);
    });
  });
}
