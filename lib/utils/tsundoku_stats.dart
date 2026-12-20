import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/purchase_info.dart';

/// 本の金額（購入情報に支払額があればその合計、無ければ定価。どちらも無ければ null）
int? bookAmount(Book book, List<PurchaseInfo> purchases) {
  final paid = purchases.map((p) => p.price).whereType<int>();
  if (paid.isNotEmpty) {
    return paid.fold<int>(0, (sum, price) => sum + price);
  }
  return book.price;
}

/// 積読を始めた日（購入情報のいちばん古い購入日、無ければ本の登録日）
///
/// 未購入から「購入した」にした日は記録していないため、購入日か登録日で代える。
DateTime tsundokuSince(Book book, List<PurchaseInfo> purchases) {
  final purchased = purchases.map((p) => p.purchasedAt).whereType<DateTime>();
  if (purchased.isEmpty) {
    return book.createdAt;
  }
  return purchased.reduce((a, b) => a.isBefore(b) ? a : b);
}

/// 積んでいる期間の区切り
enum TsundokuPeriod {
  /// 1か月未満
  underOneMonth,

  /// 1か月以上・半年未満
  underSixMonths,

  /// 半年以上・1年未満
  underOneYear,

  /// 1年以上
  oneYearOrMore,
}

/// いちばん長く積んでいる本
typedef LongestTsundoku = ({Book book, int days});

/// 積読の冊数・金額・期間のまとめ
class TsundokuStats {
  const TsundokuStats({
    required this.count,
    required this.totalAmount,
    required this.unpricedCount,
    required this.longest,
    required this.averageDays,
    required this.periodCounts,
    required this.addedThisMonth,
    required this.startedThisMonth,
  });

  /// [books] のうち積読の本をまとめる（[purchases] は本の ID ごとの購入情報）
  ///
  /// - 金額: [bookAmount]。金額の分からない本は合計に入れず、[unpricedCount] に数える
  /// - 期間: [tsundokuSince] から [now] までの日数（日付で数える）
  /// - 今月積んだ: 未購入以外の本で、積読を始めた日（[tsundokuSince]）が今月の本
  /// - 今月読み始めた: 読み始めた日が今月の本（積読から読書中・読了にした本）
  factory TsundokuStats.of(
    List<Book> books,
    Map<String, List<PurchaseInfo>> purchases, {
    required DateTime now,
  }) {
    final today = _dateOf(now);
    List<PurchaseInfo> purchasesOf(Book book) => purchases[book.id] ?? const [];
    bool isThisMonth(DateTime date) =>
        date.year == now.year && date.month == now.month;

    final tsundoku = [
      for (final book in books)
        if (book.status == ReadingStatus.tsundoku) book,
    ];
    var total = 0;
    var unpriced = 0;
    LongestTsundoku? longest;
    var daysSum = 0;
    final periodCounts = {
      for (final period in TsundokuPeriod.values) period: 0,
    };
    for (final book in tsundoku) {
      final amount = bookAmount(book, purchasesOf(book));
      if (amount == null) {
        unpriced++;
      } else {
        total += amount;
      }
      final since = _dateOf(tsundokuSince(book, purchasesOf(book)));
      // 購入日が未来になっていても、0日として数える
      final days = today.difference(since).inDays.clamp(0, 1 << 31);
      daysSum += days;
      if (longest == null || days > longest.days) {
        longest = (book: book, days: days);
      }
      periodCounts.update(_periodOf(since, today), (count) => count + 1);
    }

    return TsundokuStats(
      count: tsundoku.length,
      totalAmount: total,
      unpricedCount: unpriced,
      longest: longest,
      averageDays: tsundoku.isEmpty ? null : daysSum / tsundoku.length,
      periodCounts: periodCounts,
      addedThisMonth: books
          .where(
            (b) =>
                b.status != ReadingStatus.wishlist &&
                isThisMonth(tsundokuSince(b, purchasesOf(b))),
          )
          .length,
      startedThisMonth: books
          .where((b) => b.startedAt != null && isThisMonth(b.startedAt!))
          .length,
    );
  }

  /// 積読の冊数
  final int count;

  /// 金額の分かる積読の合計（円）
  final int totalAmount;

  /// 金額の分からない積読の冊数
  final int unpricedCount;

  /// いちばん長く積んでいる本（積読が無ければ null）
  final LongestTsundoku? longest;

  /// 積んでいる平均日数（積読が無ければ null）
  final double? averageDays;

  /// 期間ごとの冊数
  final Map<TsundokuPeriod, int> periodCounts;

  /// 今月積んだ冊数
  final int addedThisMonth;

  /// 今月読み始めた冊数
  final int startedThisMonth;

  static DateTime _dateOf(DateTime time) =>
      DateTime(time.year, time.month, time.day);

  /// 積み始めた日 [since] から [today] までの期間の区切り（月は暦で数える）
  static TsundokuPeriod _periodOf(DateTime since, DateTime today) {
    DateTime monthsAgo(int months) =>
        DateTime(today.year, today.month - months, today.day);
    if (since.isAfter(monthsAgo(1))) {
      return TsundokuPeriod.underOneMonth;
    }
    if (since.isAfter(monthsAgo(6))) {
      return TsundokuPeriod.underSixMonths;
    }
    if (since.isAfter(monthsAgo(12))) {
      return TsundokuPeriod.underOneYear;
    }
    return TsundokuPeriod.oneYearOrMore;
  }
}
