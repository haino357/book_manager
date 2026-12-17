import 'package:book_manager/models/purchase_info.dart';
import 'package:book_manager/providers/purchase_info_provider.dart';
import 'package:book_manager/repositories/purchase_info_repository.dart';
import 'package:book_manager/screens/purchase_info_form_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// メモリ上で購入情報を保持するリポジトリ（DBに触れない）
class _FakePurchaseInfoRepository extends PurchaseInfoRepository {
  final purchases = <PurchaseInfo>[];

  @override
  Future<PurchaseInfo> addPurchaseInfo({
    required String bookId,
    required PurchaseInfoDraft draft,
  }) async {
    final purchase = PurchaseInfo.fromDraft(
      id: purchases.length + 1,
      bookId: bookId,
      draft: draft,
    );
    purchases.add(purchase);
    return purchase;
  }

  @override
  Future<PurchaseInfo> updatePurchaseInfo(
    PurchaseInfo purchase,
    PurchaseInfoDraft draft,
  ) async {
    final updated = PurchaseInfo.fromDraft(
      id: purchase.id,
      bookId: purchase.bookId,
      draft: draft,
    );
    purchases.add(updated);
    return updated;
  }
}

void main() {
  late _FakePurchaseInfoRepository repository;

  setUp(() {
    repository = _FakePurchaseInfoRepository();
  });

  Future<void> pumpForm(WidgetTester tester, {PurchaseInfo? purchase}) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          purchaseInfoRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          home: PurchaseInfoFormScreen(bookId: 'book-1', purchase: purchase),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder chip(String label) => find.widgetWithText(ChoiceChip, label);

  testWidgets('紙の本では紙の購入先だけを出し、読み放題は出さない', (WidgetTester tester) async {
    await pumpForm(tester);

    expect(chip('書店'), findsOneWidget);
    expect(chip('Kindle'), findsNothing);
    expect(find.text('読み放題'), findsNothing);
  });

  testWidgets('電子書籍にすると電子書籍の購入先と読み放題を出す', (WidgetTester tester) async {
    await pumpForm(tester);

    await tester.tap(chip('電子書籍'));
    await tester.pumpAndSettle();

    expect(chip('Kindle'), findsOneWidget);
    expect(chip('書店'), findsNothing);
    expect(find.text('読み放題'), findsOneWidget);
  });

  testWidgets('形態を変えると選べなくなった購入先は外れる', (WidgetTester tester) async {
    await pumpForm(tester);

    await tester.tap(chip('電子書籍'));
    await tester.pumpAndSettle();
    await tester.tap(chip('Kindle'));
    await tester.pumpAndSettle();
    await tester.tap(chip('紙の本'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    final purchase = repository.purchases.single;
    expect(purchase.format, BookFormat.paper);
    expect(purchase.platform, isNull);
  });

  testWidgets('電子書籍・読み放題・支払額・備考を入力して保存する', (WidgetTester tester) async {
    await pumpForm(tester);

    await tester.tap(chip('電子書籍'));
    await tester.pumpAndSettle();
    await tester.tap(chip('Kindle'));
    await tester.pumpAndSettle();
    await tester.tap(chip('Kindle Unlimited'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, '支払額'), '0');
    await tester.enterText(find.widgetWithText(TextFormField, '備考'), '読み放題');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    final purchase = repository.purchases.single;
    expect(purchase.bookId, 'book-1');
    expect(purchase.format, BookFormat.ebook);
    expect(purchase.platform, BookPlatform.kindle);
    expect(purchase.subscription, SubscriptionService.kindleUnlimited);
    expect(purchase.price, 0);
    expect(purchase.note, '読み放題');
    // 購入日は今日が初期値
    expect(purchase.purchasedAt, isNotNull);
  });

  testWidgets('購入先「その他」では名前を自由入力できる', (WidgetTester tester) async {
    await pumpForm(tester);

    await tester.tap(chip('その他'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, '購入先の名前'),
      'フリマアプリ',
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(repository.purchases.single.platformLabel, 'フリマアプリ');
  });

  testWidgets('購入日はクリアできる', (WidgetTester tester) async {
    await pumpForm(tester);

    await tester.tap(find.byTooltip('日付をクリア'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(repository.purchases.single.purchasedAt, isNull);
  });

  testWidgets('編集時は保存済みの内容を表示し、更新する', (WidgetTester tester) async {
    await pumpForm(
      tester,
      purchase: PurchaseInfo.fromDraft(
        id: 7,
        bookId: 'book-1',
        draft: const PurchaseInfoDraft(
          platform: BookPlatform.bookstore,
          price: 1980,
        ),
      ),
    );

    expect(find.text('購入情報を編集'), findsOneWidget);
    expect(tester.widget<ChoiceChip>(chip('書店')).selected, isTrue);

    await tester.enterText(find.widgetWithText(TextFormField, '支払額'), '1500');
    await tester.tap(find.text('更新'));
    await tester.pumpAndSettle();

    final updated = repository.purchases.single;
    expect(updated.id, 7);
    expect(updated.platform, BookPlatform.bookstore);
    expect(updated.price, 1500);
  });
}
