import 'dart:convert';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book_search_result.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:http/http.dart' as http;

const _log = AppLogger('BookSearch');

/// 書籍検索の失敗を表す例外
class BookSearchException implements Exception {
  const BookSearchException(this.message, {this.statusCode});

  /// 利用者に表示するメッセージ
  final String message;

  /// HTTPステータスコード（通信自体の失敗時は null）
  final int? statusCode;

  @override
  String toString() {
    return statusCode == null ? message : '$message ($statusCode)';
  }
}

/// Google Books APIを使った書籍検索サービス
class BookSearchService {
  BookSearchService({http.Client? client, String? apiKey})
    : _client = client ?? http.Client(),
      _apiKey = apiKey ?? _apiKeyFromEnvironment;

  final http.Client _client;
  final String _apiKey;

  static const _baseUrl = 'https://www.googleapis.com/books/v1/volumes';

  /// ビルド時に `--dart-define(-from-file)` で渡すAPIキー
  ///
  /// 未設定でも検索はできるが、キーなしの呼び出しは利用回数の上限に
  /// すぐ達するため、HTTP 429 で失敗しやすい。
  static const _apiKeyFromEnvironment = String.fromEnvironment(
    'GOOGLE_BOOKS_API_KEY',
  );

  /// ISBNとみなす入力（ハイフン・空白を除いた後の値）
  ///
  /// ISBN-10 は末尾がチェックディジットの X になる場合がある。
  static final _isbnPattern = RegExp(r'^(\d{9}[\dXx]|\d{13})$');

  /// クエリで書籍を検索
  ///
  /// ハイフン・空白を除いて10桁または13桁のISBNになる場合はISBN検索、
  /// それ以外はキーワード検索を行う。
  Future<List<BookSearchResult>> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return [];
    }

    final uri = Uri.parse(_baseUrl).replace(
      queryParameters: {
        'q': buildQuery(trimmed),
        'maxResults': '20',
        'printType': 'books',
        if (_apiKey.isNotEmpty) 'key': _apiKey,
      },
    );

    // URL には API キーが入るため、ログには書かない
    _log.debug('書籍を検索する（${trimmed.length}文字）');
    final http.Response response;
    try {
      response = await _client.get(uri);
    } on Exception catch (e, stackTrace) {
      _log.warning('書籍検索の通信に失敗', e, stackTrace);
      throw const BookSearchException(AppStrings.searchNetworkError);
    }

    if (response.statusCode != 200) {
      _log.warning('書籍検索がエラーを返した（HTTP ${response.statusCode}）');
      throw BookSearchException(
        _messageForStatus(response.statusCode),
        statusCode: response.statusCode,
      );
    }

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final items = json['items'] as List<dynamic>?;

    _log.debug('書籍検索の結果: ${items?.length ?? 0}件');
    if (items == null) {
      return [];
    }

    return items
        .map(
          (item) => BookSearchResult.fromGoogleBooksJson(
            item as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  /// 入力から Google Books API の検索クエリを作る
  static String buildQuery(String input) {
    final normalized = input.replaceAll(RegExp(r'[-\s]'), '');
    if (_isbnPattern.hasMatch(normalized)) {
      return 'isbn:${normalized.toUpperCase()}';
    }
    // intitle: はタイトルに語が含まれる本だけに絞られ、日本語では
    // 見つからないことが多いため、キーワード全体で検索する
    return input;
  }

  static String _messageForStatus(int statusCode) {
    switch (statusCode) {
      case 429:
        return AppStrings.searchRateLimited;
      case 400:
      case 403:
        return AppStrings.searchServiceUnavailable;
      default:
        return AppStrings.searchFailed;
    }
  }
}
