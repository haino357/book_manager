import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/purchase_info.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/purchase_info_provider.dart';
import 'package:book_manager/screens/book_detail_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 詳細画面の本をメモリ上で保持し、更新を反映するNotifier（DBに触れない）
class _FakeBooksNotifier extends BooksNotifier {
  _FakeBooksNotifier(this.current);
  Book current;

  @override
  Future<List<Book>> build() async => [current];

  @override
  Future<void> updateBookStatus(String bookId, ReadingStatus status) async {
    current = current.copyWith(status: status);
    state = AsyncData([current]);
  }

  @override
  Future<void> toggleFavorite(Book book) async {
    current = current.copyWith(isFavorite: !book.isFavorite);
    state = AsyncData([current]);
  }

  @override
  Future<void> updateBook(Book book) async {
    current = book;
    state = AsyncData([current]);
  }

  @override
  Future<void> toggleNextToRead(Book book) async {
    current = current.copyWith(nextOrder: book.isInNextToRead ? null : 3);
    state = AsyncData([current]);
  }
}

Future<_FakeBooksNotifier> _pumpDetail(
  WidgetTester tester,
  Book book, {
  List<PurchaseInfo> purchases = const [],
}) async {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final notifier = _FakeBooksNotifier(book);
  // 同じテストの中で開き直すときに、前の ProviderScope を残さない
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        booksProvider.overrideWith(() => notifier),
        bookMemosProvider(book.id).overrideWith((ref) async => []),
        readingHistoriesProvider(book.id).overrideWith((ref) async => []),
        purchaseInfosProvider(book.id).overrideWith((ref) async => purchases),
      ],
      child: MaterialApp(home: BookDetailScreen(bookId: book.id)),
    ),
  );
  await tester.pumpAndSettle();
  return notifier;
}

Book _book({
  int? price,
  ReadingStatus status = ReadingStatus.tsundoku,
  bool isFavorite = false,
}) {
  return Book(
    id: 'x',
    title: 'こころ',
    author: '夏目漱石',
    status: status,
    createdAt: DateTime(2026),
    price: price,
    isFavorite: isFavorite,
  );
}

/// 詳細情報の「価格」行に表示されている値
Finder _priceValue(String value) {
  return find.descendant(
    of: find.ancestor(of: find.text('価格'), matching: find.byType(Row)).first,
    matching: find.text(value),
  );
}

void main() {
  testWidgets('価格を3桁区切りの円で表示する', (WidgetTester tester) async {
    await _pumpDetail(tester, _book(price: 12800));

    expect(_priceValue('¥12,800'), findsOneWidget);
  });

  testWidgets('価格が未入力なら未設定と表示する', (WidgetTester tester) async {
    await _pumpDetail(tester, _book());

    expect(_priceValue('未設定'), findsOneWidget);
  });

  testWidgets('積読を含む4つのステータスを切り替えられる', (WidgetTester tester) async {
    await _pumpDetail(tester, _book());

    final button = tester.widget<SegmentedButton<ReadingStatus>>(
      find.byType(SegmentedButton<ReadingStatus>),
    );
    expect(button.selected, {ReadingStatus.tsundoku});
    expect(button.segments.map((s) => s.value), ReadingStatus.values);
  });

  testWidgets('未購入の本は「購入した」で積読に移せる', (WidgetTester tester) async {
    final notifier = await _pumpDetail(
      tester,
      _book(status: ReadingStatus.wishlist),
    );

    await tester.tap(find.text('購入した'));
    await tester.pumpAndSettle();

    expect(notifier.current.status, ReadingStatus.tsundoku);
    expect(find.text('積読に移しました'), findsOneWidget);
    // 積読になったのでボタンは消える
    expect(find.text('購入した'), findsNothing);
  });

  testWidgets('「積読に移しました」は「購入情報を記録」を押さなくても時間がたつと消える', (
    WidgetTester tester,
  ) async {
    await _pumpDetail(tester, _book(status: ReadingStatus.wishlist));

    await tester.tap(find.text('購入した'));
    await tester.pumpAndSettle();
    expect(find.text('購入情報を記録'), findsOneWidget);

    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();

    expect(find.text('積読に移しました'), findsNothing);
  });

  testWidgets('積読・未購入の本は「次に読む」に足して、外せる', (WidgetTester tester) async {
    final notifier = await _pumpDetail(tester, _book());

    await tester.tap(find.text('次に読むに追加'));
    await tester.pumpAndSettle();
    expect(notifier.current.nextOrder, 3);
    expect(find.text('次に読むから外す（3番目）'), findsOneWidget);

    await tester.tap(find.text('次に読むから外す（3番目）'));
    await tester.pumpAndSettle();
    expect(notifier.current.nextOrder, isNull);
    expect(find.text('次に読むに追加'), findsOneWidget);
  });

  testWidgets('未購入の本にも「次に読む」のボタンを出し、読書中・読了の本には出さない', (
    WidgetTester tester,
  ) async {
    await _pumpDetail(tester, _book(status: ReadingStatus.wishlist));
    expect(find.text('次に読むに追加'), findsOneWidget);

    for (final status in [ReadingStatus.reading, ReadingStatus.completed]) {
      await _pumpDetail(tester, _book(status: status));
      expect(find.text('次に読むに追加'), findsNothing, reason: status.name);
    }
  });

  testWidgets('未購入以外の本には「購入した」ボタンを出さない', (WidgetTester tester) async {
    await _pumpDetail(tester, _book());

    expect(find.text('購入した'), findsNothing);
  });

  testWidgets('AppBar のハートでお気に入りを切り替えられる', (WidgetTester tester) async {
    final notifier = await _pumpDetail(tester, _book());

    await tester.tap(find.byTooltip('お気に入りに追加'));
    await tester.pumpAndSettle();

    expect(notifier.current.isFavorite, isTrue);
    expect(find.byTooltip('お気に入りから外す'), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsOneWidget);
  });

  testWidgets('購入情報が無いときはその旨を表示する', (WidgetTester tester) async {
    await _pumpDetail(tester, _book());

    expect(find.text('購入情報'), findsOneWidget);
    expect(find.text('購入情報はまだありません'), findsOneWidget);
  });

  testWidgets('購入情報を形態・購入先・読み放題・支払額つきで表示する', (WidgetTester tester) async {
    await _pumpDetail(
      tester,
      _book(),
      purchases: [
        PurchaseInfo.fromDraft(
          id: 1,
          bookId: 'x',
          draft: PurchaseInfoDraft(
            platform: BookPlatform.amazon,
            purchasedAt: DateTime(2025, 6, 15),
            price: 1980,
          ),
        ),
        PurchaseInfo.fromDraft(
          id: 2,
          bookId: 'x',
          draft: const PurchaseInfoDraft(
            format: BookFormat.ebook,
            platform: BookPlatform.kindle,
            subscription: SubscriptionService.kindlePlus,
          ),
        ),
      ],
    );

    expect(find.text('紙の本（Amazon）'), findsOneWidget);
    expect(find.text('2025/06/15'), findsOneWidget);
    expect(find.text('¥1,980'), findsOneWidget);
    expect(find.text('電子書籍（Kindle）'), findsOneWidget);
    expect(find.text('Kindle+'), findsOneWidget);
  });

  testWidgets('「購入した」の後に購入情報を記録する導線を出す', (WidgetTester tester) async {
    await _pumpDetail(tester, _book(status: ReadingStatus.wishlist));

    await tester.tap(find.text('購入した'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(SnackBarAction, '購入情報を記録'), findsOneWidget);
  });

  group('詳細情報のその場での修正', () {
    testWidgets('価格を鉛筆ボタンから修正できる', (WidgetTester tester) async {
      final notifier = await _pumpDetail(tester, _book(price: 1980));

      await tester.tap(find.byTooltip('価格を編集'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextFormField),
        ),
        '1500',
      );
      await tester.tap(find.widgetWithText(FilledButton, '保存'));
      await tester.pumpAndSettle();

      expect(notifier.current.price, 1500);
      expect(_priceValue('¥1,500'), findsOneWidget);
    });

    testWidgets('価格を空にすると未設定になる', (WidgetTester tester) async {
      final notifier = await _pumpDetail(tester, _book(price: 1980));

      await tester.tap(find.byTooltip('価格を編集'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextFormField),
        ),
        '',
      );
      await tester.tap(find.widgetWithText(FilledButton, '保存'));
      await tester.pumpAndSettle();

      expect(notifier.current.price, isNull);
      expect(_priceValue('未設定'), findsOneWidget);
    });

    testWidgets('大きすぎる価格はエラーを出して保存しない', (WidgetTester tester) async {
      final notifier = await _pumpDetail(tester, _book(price: 1980));

      await tester.tap(find.byTooltip('価格を編集'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextFormField),
        ),
        '99999999999999999999',
      );
      await tester.tap(find.widgetWithText(FilledButton, '保存'));
      await tester.pumpAndSettle();

      expect(find.text('価格が大きすぎます'), findsOneWidget);
      expect(notifier.current.price, 1980);
    });

    testWidgets('ISBN を修正でき、キャンセルすると変わらない', (WidgetTester tester) async {
      final notifier = await _pumpDetail(tester, _book());

      await tester.tap(find.byTooltip('ISBNを編集'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextFormField),
        ),
        ' 9784101010014 ',
      );
      await tester.tap(find.widgetWithText(FilledButton, '保存'));
      await tester.pumpAndSettle();
      expect(notifier.current.isbn, '9784101010014');

      await tester.tap(find.byTooltip('ISBNを編集'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextFormField),
        ),
        'xxx',
      );
      await tester.tap(find.text('キャンセル'));
      await tester.pumpAndSettle();
      expect(notifier.current.isbn, '9784101010014');
    });
  });

  group('読書の進み具合', () {
    Book readingBook({int? totalPages, int? currentPage}) {
      return Book(
        id: 'x',
        title: 'こころ',
        author: '夏目漱石',
        status: ReadingStatus.reading,
        createdAt: DateTime(2026),
        startedAt: DateTime(2026, 12),
        totalPages: totalPages,
        currentPage: currentPage,
      );
    }

    Future<void> enterPage(WidgetTester tester, String value) async {
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextFormField),
        ),
        value,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, '保存'),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('読書中の本はページ数と％、バーを表示する', (WidgetTester tester) async {
      await _pumpDetail(tester, readingBook(totalPages: 320, currentPage: 120));

      expect(find.text('読書の進み具合'), findsOneWidget);
      expect(find.text('120 / 320ページ（37%）'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('320ページ'), findsOneWidget);
    });

    testWidgets('読書中以外の本は進み具合を表示しない', (WidgetTester tester) async {
      await _pumpDetail(tester, _book());

      expect(find.text('読書の進み具合'), findsNothing);
    });

    testWidgets('「ページを更新」で読んだページを変えられる', (WidgetTester tester) async {
      final notifier = await _pumpDetail(
        tester,
        readingBook(totalPages: 320, currentPage: 120),
      );

      await tester.tap(find.text('ページを更新'));
      await tester.pumpAndSettle();
      await enterPage(tester, '200');

      expect(notifier.current.currentPage, 200);
      expect(find.text('200 / 320ページ（62%）'), findsOneWidget);
    });

    testWidgets('総ページ数より大きい読んだページは保存できない', (WidgetTester tester) async {
      final notifier = await _pumpDetail(
        tester,
        readingBook(totalPages: 320, currentPage: 120),
      );

      await tester.tap(find.text('ページを更新'));
      await tester.pumpAndSettle();
      await enterPage(tester, '321');

      expect(find.text('総ページ数（320ページ）以下で入力してください'), findsOneWidget);
      expect(notifier.current.currentPage, 120);
    });

    testWidgets('総ページ数が分からない本は、読んだページと案内を表示する', (WidgetTester tester) async {
      await _pumpDetail(tester, readingBook(currentPage: 50));

      expect(find.text('50ページまで読みました'), findsOneWidget);
      expect(find.text('総ページ数を入れると、進み具合を％で表示できます'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('総ページ数を読んだページより小さくすると、読んだページも合わせる', (
      WidgetTester tester,
    ) async {
      final notifier = await _pumpDetail(
        tester,
        readingBook(totalPages: 320, currentPage: 300),
      );

      await tester.tap(find.byTooltip('総ページ数を編集'));
      await tester.pumpAndSettle();
      await enterPage(tester, '250');

      expect(notifier.current.totalPages, 250);
      expect(notifier.current.currentPage, 250);
    });
  });

  testWidgets('編集画面で保存して戻ると、詳細画面にすぐ反映される', (WidgetTester tester) async {
    final notifier = await _pumpDetail(tester, _book(price: 990));

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('編集'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'タイトル *'),
      'こころ（改版）',
    );
    await tester.enterText(find.widgetWithText(TextFormField, '価格'), '1200');
    await tester.tap(find.widgetWithText(FilledButton, '更新'));
    await tester.pumpAndSettle();

    expect(notifier.current.title, 'こころ（改版）');
    expect(find.byType(BookDetailScreen), findsOneWidget);
    expect(find.text('こころ（改版）'), findsOneWidget);
    expect(_priceValue('¥1,200'), findsOneWidget);
  });
}
