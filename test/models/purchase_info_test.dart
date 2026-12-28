import 'package:book_manager/models/purchase_info.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('enum の DB 値', () {
    test('値が重複せず、fromValue で元に戻る', () {
      expect(
        BookFormat.values.map((f) => f.value).toSet(),
        hasLength(BookFormat.values.length),
      );
      expect(
        BookPlatform.values.map((p) => p.value).toSet(),
        hasLength(BookPlatform.values.length),
      );
      expect(
        SubscriptionService.values.map((s) => s.value).toSet(),
        hasLength(SubscriptionService.values.length),
      );
      for (final f in BookFormat.values) {
        expect(BookFormat.fromValue(f.value), f);
      }
      for (final p in BookPlatform.values) {
        expect(BookPlatform.fromValue(p.value), p);
      }
      for (final s in SubscriptionService.values) {
        expect(SubscriptionService.fromValue(s.value), s);
      }
    });

    test('知らない値は既定値になる', () {
      expect(BookFormat.fromValue(42), BookFormat.paper);
      expect(BookPlatform.fromValue(42), BookPlatform.other);
      expect(BookPlatform.fromValue(null), isNull);
      expect(SubscriptionService.fromValue(42), SubscriptionService.none);
    });
  });

  test('形態ごとに選べる購入先が変わり、「その他」はどの形態でも選べる', () {
    expect(
      BookPlatform.forFormat(BookFormat.paper),
      containsAll([BookPlatform.bookstore, BookPlatform.other]),
    );
    expect(
      BookPlatform.forFormat(BookFormat.paper),
      isNot(contains(BookPlatform.kindle)),
    );
    expect(
      BookPlatform.forFormat(BookFormat.ebook),
      containsAll([BookPlatform.kindle, BookPlatform.other]),
    );
    expect(BookPlatform.forFormat(BookFormat.audiobook), [
      BookPlatform.audible,
      BookPlatform.audiobookJp,
      BookPlatform.other,
    ]);
  });

  test('BOOK☆WALKER は電子書籍だけで選べる', () {
    for (final format in BookFormat.values) {
      expect(
        BookPlatform.forFormat(format).contains(BookPlatform.bookWalker),
        format == BookFormat.ebook,
        reason: format.displayName,
      );
    }
  });

  group('PurchaseInfoDraft.withFormat', () {
    const ebook = PurchaseInfoDraft(
      format: BookFormat.ebook,
      platform: BookPlatform.kindle,
      subscription: SubscriptionService.kindlePlus,
    );

    test('選べなくなった購入先と読み放題を外す', () {
      final paper = ebook.withFormat(BookFormat.paper);
      expect(paper.format, BookFormat.paper);
      expect(paper.platform, isNull);
      expect(paper.subscription, SubscriptionService.none);
    });

    test('「その他」は形態を変えても残す', () {
      final draft = const PurchaseInfoDraft(
        platform: BookPlatform.other,
        customPlatform: 'フリマアプリ',
      ).withFormat(BookFormat.ebook);
      expect(draft.platform, BookPlatform.other);
      expect(draft.customPlatform, 'フリマアプリ');
    });
  });

  group('PurchaseInfo', () {
    test('toMap / fromMap で往復する', () {
      final purchase = PurchaseInfo.fromDraft(
        id: 1,
        bookId: 'book-1',
        draft: PurchaseInfoDraft(
          format: BookFormat.ebook,
          platform: BookPlatform.kindle,
          subscription: SubscriptionService.kindlePlus,
          purchasedAt: DateTime(2026, 1, 10),
          price: 0,
          note: 'セール',
        ),
      );

      final restored = PurchaseInfo.fromMap(purchase.toMap());

      expect(restored.format, BookFormat.ebook);
      expect(restored.platform, BookPlatform.kindle);
      expect(restored.subscription, SubscriptionService.kindlePlus);
      expect(restored.purchasedAt, DateTime(2026, 1, 10));
      expect(restored.price, 0);
      expect(restored.note, 'セール');
    });

    test('保存時に空の備考は null、「その他」以外の自由入力は消し、紙の本は読み放題なしにする', () {
      final purchase = PurchaseInfo.fromDraft(
        bookId: 'book-1',
        draft: const PurchaseInfoDraft(
          platform: BookPlatform.bookstore,
          customPlatform: '残っていた入力',
          subscription: SubscriptionService.kindlePlus,
          note: '  ',
        ),
      );

      expect(purchase.customPlatform, isNull);
      expect(purchase.subscription, SubscriptionService.none);
      expect(purchase.note, isNull);
    });

    test('表示用の購入先名は「その他」の自由入力を優先する', () {
      final custom = PurchaseInfo.fromDraft(
        bookId: 'b',
        draft: const PurchaseInfoDraft(
          platform: BookPlatform.other,
          customPlatform: ' フリマアプリ ',
        ),
      );
      final otherOnly = PurchaseInfo.fromDraft(
        bookId: 'b',
        draft: const PurchaseInfoDraft(platform: BookPlatform.other),
      );

      expect(custom.platformLabel, 'フリマアプリ');
      expect(otherOnly.platformLabel, 'その他');
    });
  });
}
