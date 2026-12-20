import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/purchase_info.dart';
import 'package:book_manager/utils/tsundoku_stats.dart';
import 'package:flutter_test/flutter_test.dart';

Book _book(
  String id, {
  ReadingStatus status = ReadingStatus.tsundoku,
  DateTime? createdAt,
  int? price,
  DateTime? startedAt,
}) => Book(
  id: id,
  title: id,
  author: '',
  status: status,
  createdAt: createdAt ?? DateTime(2026, 12),
  price: price,
  startedAt: startedAt,
);

PurchaseInfo _purchase(String bookId, {int? price, DateTime? purchasedAt}) =>
    PurchaseInfo(
      id: 0,
      bookId: bookId,
      format: BookFormat.paper,
      price: price,
      purchasedAt: purchasedAt,
    );

void main() {
  final now = DateTime(2026, 12, 20, 21);

  group('本の金額', () {
    test('購入情報の支払額があればその合計（定価より優先）', () {
      final book = _book('a', price: 1000);
      expect(
        bookAmount(book, [
          _purchase('a', price: 800),
          _purchase('a', price: 500),
        ]),
        1300,
      );
    });

    test('支払額の無い購入情報だけなら定価、どちらも無ければ null', () {
      expect(bookAmount(_book('a', price: 1000), [_purchase('a')]), 1000);
      expect(bookAmount(_book('a'), [_purchase('a')]), isNull);
      expect(bookAmount(_book('a'), const []), isNull);
    });
  });

  group('積読を始めた日', () {
    test('購入日があればいちばん古い購入日、無ければ登録日', () {
      final book = _book('a', createdAt: DateTime(2026, 6));
      expect(
        tsundokuSince(book, [
          _purchase('a', purchasedAt: DateTime(2026, 3)),
          _purchase('a', purchasedAt: DateTime(2026)),
          _purchase('a'),
        ]),
        DateTime(2026),
      );
      expect(tsundokuSince(book, [_purchase('a')]), DateTime(2026, 6));
    });
  });

  group('まとめ', () {
    test('積読が0冊なら、冊数・金額は0、いちばん長い・平均は無し', () {
      final stats = TsundokuStats.of(
        [_book('reading', status: ReadingStatus.reading)],
        const {},
        now: now,
      );

      expect(stats.count, 0);
      expect(stats.totalAmount, 0);
      expect(stats.unpricedCount, 0);
      expect(stats.longest, isNull);
      expect(stats.averageDays, isNull);
      expect(stats.periodCounts.values, everyElement(0));
    });

    test('積読だけを数え、金額の分からない本は合計に入れずに数える', () {
      final stats = TsundokuStats.of(
        [
          _book('定価', price: 1000),
          _book('支払額', price: 2000),
          _book('金額なし'),
          _book('読了', status: ReadingStatus.completed, price: 9999),
          _book('未購入', status: ReadingStatus.wishlist, price: 9999),
        ],
        {
          '支払額': [_purchase('支払額', price: 1500)],
        },
        now: now,
      );

      expect(stats.count, 3);
      expect(stats.totalAmount, 2500);
      expect(stats.unpricedCount, 1);
    });

    test('いちばん長い積読と平均日数（日付で数える）', () {
      final stats = TsundokuStats.of(
        [
          _book('新しい', createdAt: DateTime(2026, 12, 10, 23)),
          _book('古い', createdAt: DateTime(2026, 5, 21)),
        ],
        {
          // 購入日があれば登録日より優先する
          '新しい': [_purchase('新しい', purchasedAt: DateTime(2026, 11, 20))],
        },
        now: now,
      );

      expect(stats.longest!.book.title, '古い');
      expect(stats.longest!.days, 213);
      expect(stats.averageDays, (213 + 30) / 2);
    });

    test('期間の区切り（1か月・半年・1年ちょうどは長い方に入れる）', () {
      final stats = TsundokuStats.of(
        [
          _book('1日', createdAt: DateTime(2026, 12, 19)),
          _book('1か月ちょうど', createdAt: DateTime(2026, 11, 20)),
          _book('半年の前日', createdAt: DateTime(2026, 6, 21)),
          _book('半年ちょうど', createdAt: DateTime(2026, 6, 20)),
          _book('1年ちょうど', createdAt: DateTime(2025, 12, 20)),
          _book('2年', createdAt: DateTime(2024, 12, 20)),
        ],
        const {},
        now: now,
      );

      expect(stats.periodCounts, {
        TsundokuPeriod.underOneMonth: 1,
        TsundokuPeriod.underSixMonths: 2,
        TsundokuPeriod.underOneYear: 1,
        TsundokuPeriod.oneYearOrMore: 2,
      });
    });

    test('購入日が未来でも、0日として数える', () {
      final stats = TsundokuStats.of(
        [_book('a')],
        {
          'a': [_purchase('a', purchasedAt: DateTime(2027))],
        },
        now: now,
      );
      expect(stats.longest!.days, 0);
      expect(stats.periodCounts[TsundokuPeriod.underOneMonth], 1);
    });

    test('今月積んだ冊数（未購入は除く）と、今月読み始めた冊数', () {
      final stats = TsundokuStats.of(
        [
          _book('今月登録', createdAt: DateTime(2026, 12, 2)),
          // 今月買って、もう読み始めた本も「積んだ」に数える
          _book(
            '今月買って読書中',
            status: ReadingStatus.reading,
            createdAt: DateTime(2026),
            startedAt: DateTime(2026, 12, 5),
          ),
          _book('先月登録', createdAt: DateTime(2026, 11, 30)),
          _book(
            '今月登録の未購入',
            status: ReadingStatus.wishlist,
            createdAt: DateTime(2026, 12, 3),
          ),
          _book(
            '先月読み始めた',
            status: ReadingStatus.completed,
            createdAt: DateTime(2026),
            startedAt: DateTime(2026, 11, 30),
          ),
        ],
        {
          '今月買って読書中': [_purchase('今月買って読書中', purchasedAt: DateTime(2026, 12))],
        },
        now: now,
      );

      expect(stats.addedThisMonth, 2);
      expect(stats.startedThisMonth, 1);
    });
  });
}
