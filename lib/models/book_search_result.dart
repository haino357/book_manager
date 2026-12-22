/// 書籍検索結果のモデル
class BookSearchResult {
  const BookSearchResult({
    required this.title,
    required this.authors,
    this.publisher,
    this.isbn,
    this.coverUrl,
    this.price,
    this.pageCount,
    this.seriesVolume,
  });

  /// Google Books APIのレスポンスから生成
  factory BookSearchResult.fromGoogleBooksJson(Map<String, dynamic> json) {
    final volumeInfo = json['volumeInfo'] as Map<String, dynamic>? ?? {};

    // タイトル
    final title = volumeInfo['title'] as String? ?? '';

    // 著者（リストをカンマ区切りで結合）
    final authorsList = volumeInfo['authors'] as List<dynamic>?;
    final authors = authorsList?.map((a) => a as String).join(', ') ?? '';

    // 出版社（空白だけのときは使わない）
    final rawPublisher = (volumeInfo['publisher'] as String?)?.trim();
    final publisher = rawPublisher == null || rawPublisher.isEmpty
        ? null
        : rawPublisher;

    // ISBN（ISBN-13を優先、なければISBN-10）
    String? isbn;
    final identifiers =
        volumeInfo['industryIdentifiers'] as List<dynamic>? ?? [];
    for (final id in identifiers) {
      final idMap = id as Map<String, dynamic>;
      if (idMap['type'] == 'ISBN_13') {
        isbn = idMap['identifier'] as String?;
        break;
      }
    }
    if (isbn == null) {
      for (final id in identifiers) {
        final idMap = id as Map<String, dynamic>;
        if (idMap['type'] == 'ISBN_10') {
          isbn = idMap['identifier'] as String?;
          break;
        }
      }
    }

    // 表紙画像URL（http → https変換）
    String? coverUrl;
    final imageLinks = volumeInfo['imageLinks'] as Map<String, dynamic>?;
    if (imageLinks != null) {
      final thumbnail =
          imageLinks['thumbnail'] as String? ??
          imageLinks['smallThumbnail'] as String?;
      if (thumbnail != null) {
        coverUrl = thumbnail.replaceFirst('http://', 'https://');
      }
    }

    // 価格（定価が円で取れる場合のみ。電子書籍の販売価格などは使わない）
    int? price;
    final saleInfo = json['saleInfo'] as Map<String, dynamic>?;
    final listPrice = saleInfo?['listPrice'] as Map<String, dynamic>?;
    final amount = listPrice?['amount'] as num?;
    if (listPrice?['currencyCode'] == 'JPY' && amount != null && amount >= 0) {
      price = amount.round();
    }

    // 総ページ数（0 や不明な値は使わない）
    final rawPageCount = volumeInfo['pageCount'] as num?;
    final pageCount = rawPageCount != null && rawPageCount > 0
        ? rawPageCount.round()
        : null;

    // シリーズの巻数（Google Books の seriesInfo が取れる本だけ。例: "107"）
    final seriesInfo = volumeInfo['seriesInfo'] as Map<String, dynamic>?;
    final displayNumber = seriesInfo?['bookDisplayNumber'] as String?;
    final seriesVolume = displayNumber == null
        ? null
        : double.tryParse(displayNumber.trim());

    return BookSearchResult(
      title: title,
      authors: authors,
      publisher: publisher,
      isbn: isbn,
      coverUrl: coverUrl,
      price: price,
      pageCount: pageCount,
      seriesVolume: seriesVolume != null && seriesVolume >= 0
          ? seriesVolume
          : null,
    );
  }

  final String title;
  final String authors;

  /// 出版社
  final String? publisher;
  final String? isbn;
  final String? coverUrl;

  /// 定価（円）
  final int? price;

  /// 総ページ数
  final int? pageCount;

  /// シリーズの巻数（Google Books の seriesInfo から。取れなければ null）
  final double? seriesVolume;
}
