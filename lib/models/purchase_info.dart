import 'package:book_manager/constants/app_strings.dart';

/// copyWithでnullableフィールドをnullにクリアするためのsentinel値
const _sentinel = Object();

/// 本の形態
///
/// [value] は DB に保存する値。並び順を変えても既存データが壊れないよう、
/// 宣言順ではなく固定の値を使う。
enum BookFormat {
  paper(0, AppStrings.formatPaper),
  ebook(1, AppStrings.formatEbook),
  audiobook(2, AppStrings.formatAudiobook);

  const BookFormat(this.value, this.displayName);

  final int value;
  final String displayName;

  static BookFormat fromValue(int value) {
    return values.firstWhere((f) => f.value == value, orElse: () => paper);
  }
}

/// 購入先（どこで買った・借りた・もらったか）
///
/// [formats] はその購入先を選べる形態。「その他」はどの形態でも選べる。
enum BookPlatform {
  // 紙の本
  amazon(0, AppStrings.platformAmazon, {BookFormat.paper}),
  bookstore(1, AppStrings.platformBookstore, {BookFormat.paper}),
  secondhand(2, AppStrings.platformSecondhand, {BookFormat.paper}),
  library(3, AppStrings.platformLibrary, {BookFormat.paper}),
  gift(4, AppStrings.platformGift, {BookFormat.paper}),
  // 電子書籍
  kindle(10, AppStrings.platformKindle, {BookFormat.ebook}),
  kobo(11, AppStrings.platformKobo, {BookFormat.ebook}),
  bookLive(12, AppStrings.platformBookLive, {BookFormat.ebook}),
  honto(13, AppStrings.platformHonto, {BookFormat.ebook}),
  appleBooks(14, AppStrings.platformAppleBooks, {BookFormat.ebook}),
  googlePlay(15, AppStrings.platformGooglePlay, {BookFormat.ebook}),
  dmmBooks(16, AppStrings.platformDmmBooks, {BookFormat.ebook}),
  comicSeemore(17, AppStrings.platformComicSeemore, {BookFormat.ebook}),
  bookWalker(18, AppStrings.platformBookWalker, {BookFormat.ebook}),
  // オーディオブック
  audible(20, AppStrings.platformAudible, {BookFormat.audiobook}),
  audiobookJp(21, AppStrings.platformAudiobookJp, {BookFormat.audiobook}),
  // 共通
  other(99, AppStrings.platformOther, {
    BookFormat.paper,
    BookFormat.ebook,
    BookFormat.audiobook,
  });

  const BookPlatform(this.value, this.displayName, this.formats);

  final int value;
  final String displayName;
  final Set<BookFormat> formats;

  /// 指定した形態で選べる購入先
  static List<BookPlatform> forFormat(BookFormat format) {
    return values.where((p) => p.formats.contains(format)).toList();
  }

  static BookPlatform? fromValue(int? value) {
    if (value == null) {
      return null;
    }
    for (final platform in values) {
      if (platform.value == value) {
        return platform;
      }
    }
    return other;
  }
}

/// 読み放題サービス（電子書籍のみ選べる）
enum SubscriptionService {
  none(0, AppStrings.subscriptionNone),
  // 旧 Kindle Unlimited（2026年10月に Kindle+ に改名。DB の値はそのまま）
  kindlePlus(1, AppStrings.subscriptionKindlePlus),
  primeReading(2, AppStrings.subscriptionPrimeReading),
  koboUnlimited(3, AppStrings.subscriptionKoboUnlimited),
  bookLiveUnlimited(4, AppStrings.subscriptionBookLiveUnlimited),
  dmmUnlimited(5, AppStrings.subscriptionDmmUnlimited),
  bookWalkerUnlimited(7, AppStrings.subscriptionBookWalkerUnlimited),
  library(6, AppStrings.subscriptionLibrary),
  other(99, AppStrings.subscriptionOther);

  const SubscriptionService(this.value, this.displayName);

  final int value;
  final String displayName;

  /// 読み放題サービスを使っているかどうか（購入ではない）
  bool get isSubscription => this != none;

  static SubscriptionService fromValue(int value) {
    return values.firstWhere((s) => s.value == value, orElse: () => none);
  }
}

/// 購入情報の入力内容（保存前の値。ID と本の ID を持たない）
///
/// 購入情報の追加・編集画面と本の登録画面で共通の入力欄が扱う。
class PurchaseInfoDraft {
  const PurchaseInfoDraft({
    this.format = BookFormat.paper,
    this.platform,
    this.customPlatform,
    this.subscription = SubscriptionService.none,
    this.purchasedAt,
    this.price,
    this.note,
  });

  final BookFormat format;
  final BookPlatform? platform;

  /// 購入先が「その他」のときの自由入力
  final String? customPlatform;
  final SubscriptionService subscription;
  final DateTime? purchasedAt;

  /// 実際に支払った金額（円）。本の価格（定価）とは別に持つ
  final int? price;
  final String? note;

  /// 形態を変える。選べなくなった購入先・読み放題は外す
  PurchaseInfoDraft withFormat(BookFormat format) {
    final keepPlatform = platform != null && platform!.formats.contains(format);
    return copyWith(
      format: format,
      platform: keepPlatform ? platform : null,
      customPlatform: keepPlatform ? customPlatform : null,
      subscription: format == BookFormat.ebook
          ? subscription
          : SubscriptionService.none,
    );
  }

  /// 保存用に整える（空文字を null に、「その他」以外では自由入力を消す）
  PurchaseInfoDraft normalized() {
    final trimmedCustom = customPlatform?.trim();
    final trimmedNote = note?.trim();
    return copyWith(
      customPlatform:
          platform == BookPlatform.other &&
              trimmedCustom != null &&
              trimmedCustom.isNotEmpty
          ? trimmedCustom
          : null,
      subscription: format == BookFormat.ebook
          ? subscription
          : SubscriptionService.none,
      note: trimmedNote != null && trimmedNote.isNotEmpty ? trimmedNote : null,
    );
  }

  PurchaseInfoDraft copyWith({
    BookFormat? format,
    Object? platform = _sentinel,
    Object? customPlatform = _sentinel,
    SubscriptionService? subscription,
    Object? purchasedAt = _sentinel,
    Object? price = _sentinel,
    Object? note = _sentinel,
  }) {
    return PurchaseInfoDraft(
      format: format ?? this.format,
      platform: platform == _sentinel
          ? this.platform
          : platform as BookPlatform?,
      customPlatform: customPlatform == _sentinel
          ? this.customPlatform
          : customPlatform as String?,
      subscription: subscription ?? this.subscription,
      purchasedAt: purchasedAt == _sentinel
          ? this.purchasedAt
          : purchasedAt as DateTime?,
      price: price == _sentinel ? this.price : price as int?,
      note: note == _sentinel ? this.note : note as String?,
    );
  }
}

/// 購入情報（1冊に複数持てる。紙で買ってから電子版も買った場合など）
class PurchaseInfo {
  const PurchaseInfo({
    required this.id,
    required this.bookId,
    required this.format,
    this.platform,
    this.customPlatform,
    this.subscription = SubscriptionService.none,
    this.purchasedAt,
    this.price,
    this.note,
  }) : assert(price == null || price >= 0, 'price must not be negative');

  /// 入力内容から作成
  factory PurchaseInfo.fromDraft({
    int id = 0,
    required String bookId,
    required PurchaseInfoDraft draft,
  }) {
    final d = draft.normalized();
    return PurchaseInfo(
      id: id,
      bookId: bookId,
      format: d.format,
      platform: d.platform,
      customPlatform: d.customPlatform,
      subscription: d.subscription,
      purchasedAt: d.purchasedAt,
      price: d.price,
      note: d.note,
    );
  }

  /// Mapから作成
  factory PurchaseInfo.fromMap(Map<String, dynamic> map) {
    final purchasedAt = map['purchased_at'] as int?;
    return PurchaseInfo(
      id: map['id'] as int,
      bookId: map['book_id'] as String,
      format: BookFormat.fromValue(map['format'] as int),
      platform: BookPlatform.fromValue(map['platform'] as int?),
      customPlatform: map['custom_platform'] as String?,
      subscription: SubscriptionService.fromValue(
        map['subscription'] as int? ?? 0,
      ),
      purchasedAt: purchasedAt != null
          ? DateTime.fromMillisecondsSinceEpoch(purchasedAt)
          : null,
      price: map['price'] as int?,
      note: map['note'] as String?,
    );
  }

  final int id;
  final String bookId;
  final BookFormat format;
  final BookPlatform? platform;

  /// 購入先が「その他」のときの自由入力
  final String? customPlatform;
  final SubscriptionService subscription;
  final DateTime? purchasedAt;

  /// 実際に支払った金額（円）。本の価格（定価）とは別に持つ
  final int? price;

  /// 備考（例: セールで購入、ポイント利用）
  final String? note;

  /// 画面に表示する購入先名（「その他」で自由入力があればそれを使う）
  String? get platformLabel {
    if (platform == BookPlatform.other && customPlatform != null) {
      return customPlatform;
    }
    return platform?.displayName;
  }

  /// 編集用の入力内容に変換
  PurchaseInfoDraft toDraft() {
    return PurchaseInfoDraft(
      format: format,
      platform: platform,
      customPlatform: customPlatform,
      subscription: subscription,
      purchasedAt: purchasedAt,
      price: price,
      note: note,
    );
  }

  /// データベース用のMapに変換
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'book_id': bookId,
      'format': format.value,
      'platform': platform?.value,
      'custom_platform': customPlatform,
      'subscription': subscription.value,
      'purchased_at': purchasedAt?.millisecondsSinceEpoch,
      'price': price,
      'note': note,
    };
  }

  PurchaseInfo copyWith({int? id}) {
    return PurchaseInfo.fromDraft(
      id: id ?? this.id,
      bookId: bookId,
      draft: toDraft(),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is PurchaseInfo && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
