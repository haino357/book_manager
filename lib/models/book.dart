import 'package:book_manager/constants/app_strings.dart';

/// copyWithでnullableフィールドをnullにクリアするためのsentinel値
const _sentinel = Object();

/// 読書ステータス
///
/// 宣言順が画面上の並び順になる。DBに保存する値は [ReadingStatusExtension.value]
/// で、既存データとの互換性のため積読だけ後から追加した 3 を使う。
/// 値 0 は DB v6 までは「未読」、v7 からは「未購入」を表す
/// （v7 のマイグレーションで旧「未読」の本は積読に移している）。
enum ReadingStatus {
  wishlist, // 未購入（気になる本を登録しただけ）
  tsundoku, // 積読（購入済みだが読んでいない）
  reading, // 読書中
  completed, // 読了
}

/// 読書ステータスの表示名を取得
extension ReadingStatusExtension on ReadingStatus {
  String get displayName {
    switch (this) {
      case ReadingStatus.wishlist:
        return AppStrings.statusWishlist;
      case ReadingStatus.tsundoku:
        return AppStrings.statusTsundoku;
      case ReadingStatus.reading:
        return AppStrings.statusReading;
      case ReadingStatus.completed:
        return AppStrings.statusCompleted;
    }
  }

  int get value {
    switch (this) {
      case ReadingStatus.wishlist:
        return 0;
      case ReadingStatus.reading:
        return 1;
      case ReadingStatus.completed:
        return 2;
      case ReadingStatus.tsundoku:
        return 3;
    }
  }

  /// まだ読み始めていない（未購入・積読）かどうか
  bool get isNotStarted =>
      this == ReadingStatus.wishlist || this == ReadingStatus.tsundoku;

  static ReadingStatus fromValue(int value) {
    switch (value) {
      case 0:
        return ReadingStatus.wishlist;
      case 1:
        return ReadingStatus.reading;
      case 2:
        return ReadingStatus.completed;
      case 3:
        return ReadingStatus.tsundoku;
      default:
        return ReadingStatus.wishlist;
    }
  }
}

/// 本のモデル
class Book {
  const Book({
    required this.id,
    required this.title,
    required this.author,
    this.publisher,
    this.isbn,
    this.coverUrl,
    this.coverImage,
    this.memo,
    required this.status,
    required this.createdAt,
    this.startedAt,
    this.completedAt,
    this.rating,
    this.price,
    this.isFavorite = false,
    this.totalPages,
    this.currentPage,
    this.seriesTitle,
    this.volumeNumber,
    this.nextOrder,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? createdAt,
       assert(
         rating == null || (rating >= minRating && rating <= maxRating),
         'rating must be between $minRating and $maxRating',
       ),
       assert(price == null || price >= 0, 'price must not be negative'),
       assert(
         totalPages == null || totalPages > 0,
         'totalPages must be positive',
       ),
       assert(
         currentPage == null || currentPage >= 0,
         'currentPage must not be negative',
       ),
       assert(
         volumeNumber == null || volumeNumber >= 0,
         'volumeNumber must not be negative',
       ),
       assert(nextOrder == null || nextOrder > 0, 'nextOrder must be positive');

  /// Mapから本を作成
  factory Book.fromMap(Map<String, dynamic> map) {
    return Book(
      id: map['id'] as String,
      title: map['title'] as String,
      author: map['author'] as String? ?? '',
      publisher: map['publisher'] as String?,
      isbn: map['isbn'] as String?,
      coverUrl: map['cover_url'] as String?,
      coverImage: map['cover_image'] as String?,
      memo: map['memo'] as String?,
      status: ReadingStatusExtension.fromValue(map['status'] as int),
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      startedAt: map['started_at'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['started_at'] as int)
          : null,
      completedAt: map['completed_at'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['completed_at'] as int)
          : null,
      rating: map['rating'] as int?,
      price: map['price'] as int?,
      isFavorite: (map['is_favorite'] as int? ?? 0) == 1,
      totalPages: map['total_pages'] as int?,
      currentPage: map['current_page'] as int?,
      seriesTitle: map['series_title'] as String?,
      volumeNumber: (map['volume_number'] as num?)?.toDouble(),
      nextOrder: map['next_order'] as int?,
      updatedAt: map['updated_at'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int)
          : null,
    );
  }

  /// 評価の最小値
  static const minRating = 1;

  /// 評価の最大値
  static const maxRating = 5;

  final String id;
  final String title;
  final String author;

  /// 出版社（未入力はnull）
  final String? publisher;
  final String? isbn;
  final String? coverUrl;

  /// 撮った・選んだ表紙の写真のファイル名（アプリのフォルダの cover_images/ に置く。無ければ null）
  ///
  /// 表紙の URL より優先して表示する。
  final String? coverImage;
  final String? memo;
  final ReadingStatus status;
  final DateTime createdAt;
  final DateTime? startedAt;
  final DateTime? completedAt;

  /// 星評価（1〜5、未評価はnull）
  final int? rating;

  /// 価格（円。未入力はnull）
  final int? price;

  /// お気に入りかどうか
  final bool isFavorite;

  /// 総ページ数（未入力はnull）
  final int? totalPages;

  /// 読んだページ（どこまで読んだか。未入力はnull）
  final int? currentPage;

  /// シリーズ名（未入力はnull。同じシリーズ名の本を同じシリーズとして扱う）
  final String? seriesTitle;

  /// 巻数（「1.5巻」なども表せるよう小数。未入力はnull）
  final double? volumeNumber;

  /// 「次に読む」の順番（1 が次の1冊。リストに入っていなければ null）
  ///
  /// 本の更新（DatabaseHelper.update）では保存されない。リストへの追加・外す・並べ替えは
  /// BookRepository の専用のメソッドで行う。
  final int? nextOrder;

  /// 「次に読む」に入っているか
  bool get isInNextToRead => nextOrder != null;

  /// 更新日時（本の情報・メモ・購入情報・タグ・読書記録を変えた日時。無ければ登録日）
  ///
  /// お気に入りの付け外しなど、本棚の並びがすぐ変わると困る操作では変えない。
  final DateTime updatedAt;

  /// シリーズとしてまとめるときのキー（シリーズ名が無ければ null）
  ///
  /// 前後の空白と、英字の大文字・小文字の違いは同じシリーズとみなす。
  String? get seriesKey {
    final title = seriesTitle?.trim();
    return title == null || title.isEmpty ? null : title.toLowerCase();
  }

  /// 読書の進み具合（0.0〜1.0）
  ///
  /// 総ページ数が分からない本は null。読了の本は 1.0、
  /// 読んだページが未入力なら 0.0 とし、総ページ数を超えた分は切り捨てる。
  double? get readingProgress {
    final total = totalPages;
    if (total == null || total <= 0) {
      return null;
    }
    if (status == ReadingStatus.completed) {
      return 1;
    }
    return (currentPage ?? 0).clamp(0, total) / total;
  }

  /// 読書の進み具合（0〜100 の整数。総ページ数が分からない本は null）
  int? get readingProgressPercent {
    final progress = readingProgress;
    return progress == null ? null : (progress * 100).floor();
  }

  /// データベース用のMapに変換
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'author': author,
      'publisher': publisher,
      'isbn': isbn,
      'cover_url': coverUrl,
      'cover_image': coverImage,
      'memo': memo,
      'status': status.value,
      'created_at': createdAt.millisecondsSinceEpoch,
      'started_at': startedAt?.millisecondsSinceEpoch,
      'completed_at': completedAt?.millisecondsSinceEpoch,
      'rating': rating,
      'price': price,
      'is_favorite': isFavorite ? 1 : 0,
      'total_pages': totalPages,
      'current_page': currentPage,
      'series_title': seriesTitle,
      'volume_number': volumeNumber,
      'next_order': nextOrder,
      'updated_at': updatedAt.millisecondsSinceEpoch,
    };
  }

  /// コピーを作成（一部のフィールドを変更）
  ///
  /// nullableフィールド（publisher, isbn, coverUrl, coverImage, memo, startedAt, completedAt, rating,
  /// price, totalPages, currentPage, seriesTitle, volumeNumber, nextOrder）は明示的にnullを
  /// 渡すことで値をクリアできます。引数を省略した場合は既存の値が維持されます。
  Book copyWith({
    String? id,
    String? title,
    String? author,
    Object? publisher = _sentinel,
    Object? isbn = _sentinel,
    Object? coverUrl = _sentinel,
    Object? coverImage = _sentinel,
    Object? memo = _sentinel,
    ReadingStatus? status,
    DateTime? createdAt,
    Object? startedAt = _sentinel,
    Object? completedAt = _sentinel,
    Object? rating = _sentinel,
    Object? price = _sentinel,
    bool? isFavorite,
    Object? totalPages = _sentinel,
    Object? currentPage = _sentinel,
    Object? seriesTitle = _sentinel,
    Object? volumeNumber = _sentinel,
    Object? nextOrder = _sentinel,
    DateTime? updatedAt,
  }) {
    return Book(
      id: id ?? this.id,
      title: title ?? this.title,
      author: author ?? this.author,
      publisher: publisher == _sentinel ? this.publisher : publisher as String?,
      isbn: isbn == _sentinel ? this.isbn : isbn as String?,
      coverUrl: coverUrl == _sentinel ? this.coverUrl : coverUrl as String?,
      coverImage: coverImage == _sentinel
          ? this.coverImage
          : coverImage as String?,
      memo: memo == _sentinel ? this.memo : memo as String?,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      startedAt: startedAt == _sentinel
          ? this.startedAt
          : startedAt as DateTime?,
      completedAt: completedAt == _sentinel
          ? this.completedAt
          : completedAt as DateTime?,
      rating: rating == _sentinel ? this.rating : rating as int?,
      price: price == _sentinel ? this.price : price as int?,
      isFavorite: isFavorite ?? this.isFavorite,
      totalPages: totalPages == _sentinel
          ? this.totalPages
          : totalPages as int?,
      currentPage: currentPage == _sentinel
          ? this.currentPage
          : currentPage as int?,
      seriesTitle: seriesTitle == _sentinel
          ? this.seriesTitle
          : seriesTitle as String?,
      volumeNumber: volumeNumber == _sentinel
          ? this.volumeNumber
          : volumeNumber as double?,
      nextOrder: nextOrder == _sentinel ? this.nextOrder : nextOrder as int?,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// 全ての項目が同じときに等しい
  ///
  /// ID だけで比べると、内容を更新しても Riverpod が「変わっていない」と判断し、
  /// 画面が作り直されない（`bookByIdProvider` など）。そのため全項目で比べる。
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Book &&
        other.id == id &&
        other.title == title &&
        other.author == author &&
        other.publisher == publisher &&
        other.isbn == isbn &&
        other.coverUrl == coverUrl &&
        other.coverImage == coverImage &&
        other.memo == memo &&
        other.status == status &&
        other.createdAt == createdAt &&
        other.startedAt == startedAt &&
        other.completedAt == completedAt &&
        other.rating == rating &&
        other.price == price &&
        other.isFavorite == isFavorite &&
        other.totalPages == totalPages &&
        other.currentPage == currentPage &&
        other.seriesTitle == seriesTitle &&
        other.volumeNumber == volumeNumber &&
        other.nextOrder == nextOrder &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    title,
    author,
    publisher,
    isbn,
    coverUrl,
    coverImage,
    memo,
    status,
    createdAt,
    startedAt,
    completedAt,
    rating,
    price,
    isFavorite,
    totalPages,
    currentPage,
    seriesTitle,
    volumeNumber,
    nextOrder,
    updatedAt,
  ]);
}
