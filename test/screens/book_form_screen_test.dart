import 'dart:io';

import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/book_search_result.dart';
import 'package:book_manager/models/purchase_info.dart';
import 'package:book_manager/providers/book_search_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/cover_image_provider.dart';
import 'package:book_manager/providers/purchase_info_provider.dart';
import 'package:book_manager/repositories/book_repository.dart';
import 'package:book_manager/repositories/purchase_info_repository.dart';
import 'package:book_manager/screens/barcode_scanner_screen.dart';
import 'package:book_manager/screens/book_form_screen.dart';
import 'package:book_manager/services/cover_image_picker.dart';
import 'package:book_manager/widgets/book_cover_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 追加された本を記録するだけのNotifier（DBに触れない）
class _FakeBooksNotifier extends BooksNotifier {
  final added =
      <
        ({
          String title,
          String? publisher,
          ReadingStatus status,
          int? price,
          int? totalPages,
          int? currentPage,
          String? seriesTitle,
          double? volumeNumber,
        })
      >[];

  /// 登録・更新した本に付けた表紙の写真のファイル名
  final coverImages = <String?>[];
  final updated = <Book>[];

  @override
  Future<List<Book>> build() async => [];

  @override
  Future<void> updateBook(Book book) async {
    updated.add(book);
    coverImages.add(book.coverImage);
  }

  @override
  Future<Book> addBook({
    required String title,
    required String author,
    String? publisher,
    String? isbn,
    String? coverUrl,
    String? coverImage,
    ReadingStatus status = ReadingStatus.tsundoku,
    DateTime? startedAt,
    DateTime? completedAt,
    int? rating,
    int? price,
    int? totalPages,
    int? currentPage,
    String? seriesTitle,
    double? volumeNumber,
  }) async {
    coverImages.add(coverImage);
    added.add((
      title: title,
      publisher: publisher,
      status: status,
      price: price,
      totalPages: totalPages,
      currentPage: currentPage,
      seriesTitle: seriesTitle,
      volumeNumber: volumeNumber,
    ));
    return Book(
      id: 'new-book',
      title: title,
      author: author,
      status: status,
      createdAt: DateTime(2026),
      price: price,
    );
  }
}

/// 表紙の写真を写したことにするだけのリポジトリ（DB・ファイルに触れない）
class _FakeBookRepository extends BookRepository {
  final savedFrom = <String>[];

  @override
  Future<String> saveCoverImageFile(String sourcePath) async {
    savedFrom.add(sourcePath);
    return 'cover-${savedFrom.length}.jpg';
  }
}

/// 写真を撮る・選ぶ・切り抜く代わりに、決めておいたパスを返す
class _FakeCoverPicker extends CoverImagePicker {
  String? photo;
  String? library;
  PlatformException? error;

  @override
  Future<String?> takePhoto() async {
    if (error case final e?) {
      throw e;
    }
    return photo;
  }

  @override
  Future<String?> pickFromLibrary() async => library;
}

/// 追加された購入情報を記録するだけのリポジトリ（DBに触れない）
class FakePurchaseInfoRepository extends PurchaseInfoRepository {
  final purchases = <PurchaseInfo>[];

  @override
  Future<PurchaseInfo> addPurchaseInfo({
    required String bookId,
    required PurchaseInfoDraft draft,
  }) async {
    final purchase = PurchaseInfo.fromDraft(bookId: bookId, draft: draft);
    purchases.add(purchase);
    return purchase;
  }

  @override
  Future<List<PurchaseInfo>> getPurchaseInfosByBookId(String bookId) async {
    return purchases.where((p) => p.bookId == bookId).toList();
  }
}

const _kokoro = BookSearchResult(
  title: 'こころ',
  authors: '夏目漱石',
  publisher: '岩波書店',
  price: 1980,
  pageCount: 326,
);

/// 検索結果として返す本（テストごとに変える）
var _searchResults = const [_kokoro];

/// 最初から検索結果を返すNotifier（ネットワークに触れない）
class _FakeBookSearchNotifier extends BookSearchNotifier {
  @override
  Future<List<BookSearchResult>> build() async => _searchResults;

  @override
  Future<void> search(String query) async {
    _searchedQueries.add(query);
    state = AsyncValue.data(_searchResults);
  }
}

/// 検索した言葉（テストごとに空にする）
final _searchedQueries = <String>[];

/// バーコードの読み取り画面の代わりに返す ISBN（null なら閉じた扱い）
String? _scannedIsbn;

void main() {
  late _FakeBooksNotifier booksNotifier;
  late FakePurchaseInfoRepository purchaseRepository;
  late _FakeBookRepository bookRepository;
  late _FakeCoverPicker coverPicker;

  setUp(() {
    booksNotifier = _FakeBooksNotifier();
    purchaseRepository = FakePurchaseInfoRepository();
    bookRepository = _FakeBookRepository();
    coverPicker = _FakeCoverPicker();
    _searchResults = const [_kokoro];
    _searchedQueries.clear();
    _scannedIsbn = null;
  });

  Future<void> pumpForm(WidgetTester tester, {Book? book}) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          booksProvider.overrideWith(() => booksNotifier),
          bookSearchProvider.overrideWith(_FakeBookSearchNotifier.new),
          purchaseInfoRepositoryProvider.overrideWithValue(purchaseRepository),
          bookRepositoryProvider.overrideWithValue(bookRepository),
          coverImagePickerProvider.overrideWithValue(coverPicker),
          coverImageDirectoryProvider.overrideWith(
            (ref) async => Directory.systemTemp,
          ),
          // カメラは使えないため、読み取り画面を開かずに ISBN を返す
          barcodeScannerLauncherProvider.overrideWithValue(
            (context) async => _scannedIsbn,
          ),
        ],
        child: MaterialApp(home: BookFormScreen(book: book)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Set<ReadingStatus> selectedStatus(WidgetTester tester) {
    return tester
        .widget<SegmentedButton<ReadingStatus>>(
          find.byType(SegmentedButton<ReadingStatus>),
        )
        .selected;
  }

  Finder priceField() => find.widgetWithText(TextFormField, '価格');
  Finder totalPagesField() => find.widgetWithText(TextFormField, '総ページ数');
  Finder currentPageField() => find.widgetWithText(TextFormField, '読んだページ');

  group('ページ数', () {
    testWidgets('読んだページの欄は読書中のときだけ表示する', (WidgetTester tester) async {
      await pumpForm(tester);

      expect(totalPagesField(), findsOneWidget);
      expect(currentPageField(), findsNothing);

      await tester.tap(find.text('読書中'));
      await tester.pumpAndSettle();
      expect(currentPageField(), findsOneWidget);

      await tester.tap(find.text('読了'));
      await tester.pumpAndSettle();
      expect(currentPageField(), findsNothing);
    });

    testWidgets('読書中で総ページ数と読んだページを入れて登録できる', (WidgetTester tester) async {
      await pumpForm(tester);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'タイトル *'),
        'こころ',
      );
      await tester.enterText(totalPagesField(), '320');
      await tester.tap(find.text('読書中'));
      await tester.pumpAndSettle();
      await tester.enterText(currentPageField(), '120');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      final added = booksNotifier.added.single;
      expect(added.totalPages, 320);
      expect(added.currentPage, 120);
    });

    testWidgets('総ページ数より大きい読んだページ・0ページの総ページ数は登録できない', (
      WidgetTester tester,
    ) async {
      await pumpForm(tester);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'タイトル *'),
        'こころ',
      );
      await tester.enterText(totalPagesField(), '320');
      await tester.tap(find.text('読書中'));
      await tester.pumpAndSettle();
      await tester.enterText(currentPageField(), '400');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(find.text('総ページ数（320ページ）以下で入力してください'), findsOneWidget);
      expect(booksNotifier.added, isEmpty);

      await tester.enterText(totalPagesField(), '0');
      await tester.enterText(currentPageField(), '');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(find.text('1以上の数を入力してください'), findsOneWidget);
      expect(booksNotifier.added, isEmpty);
    });
  });

  testWidgets('新規登録の初期ステータスは積読', (WidgetTester tester) async {
    await pumpForm(tester);

    expect(selectedStatus(tester), {ReadingStatus.tsundoku});
  });

  testWidgets('編集時は本のステータスと価格を表示する', (WidgetTester tester) async {
    await pumpForm(
      tester,
      book: Book(
        id: 'x',
        title: 'こころ',
        author: '',
        status: ReadingStatus.wishlist,
        createdAt: DateTime(2026),
        price: 880,
      ),
    );

    expect(selectedStatus(tester), {ReadingStatus.wishlist});
    expect(
      find.descendant(of: priceField(), matching: find.text('880')),
      findsOneWidget,
    );
  });

  testWidgets('価格を入力して保存すると数値で登録する', (WidgetTester tester) async {
    await pumpForm(tester);

    await tester.enterText(find.widgetWithText(TextFormField, 'タイトル *'), 'こころ');
    await tester.enterText(priceField(), '1980');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(booksNotifier.added.single.title, 'こころ');
    expect(booksNotifier.added.single.status, ReadingStatus.tsundoku);
    expect(booksNotifier.added.single.price, 1980);
  });

  testWidgets('価格が空なら未入力として登録する', (WidgetTester tester) async {
    await pumpForm(tester);

    await tester.enterText(find.widgetWithText(TextFormField, 'タイトル *'), 'こころ');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(booksNotifier.added.single.price, isNull);
  });

  testWidgets('価格欄は数字以外を受け付けない', (WidgetTester tester) async {
    await pumpForm(tester);

    await tester.enterText(priceField(), '1,980円');

    expect(
      find.descendant(of: priceField(), matching: find.text('1980')),
      findsOneWidget,
    );
  });

  testWidgets('大きすぎる価格はエラーを表示して保存しない', (WidgetTester tester) async {
    await pumpForm(tester);

    await tester.enterText(find.widgetWithText(TextFormField, 'タイトル *'), 'こころ');
    // int の上限（約 9.2 × 10^18）を超える桁数
    await tester.enterText(priceField(), '99999999999999999999');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('価格が大きすぎます'), findsOneWidget);
    expect(booksNotifier.added, isEmpty);
  });

  testWidgets('書籍検索で選んだ本の価格を自動入力する', (WidgetTester tester) async {
    await pumpForm(tester);

    await tester.tap(find.byTooltip('書籍を検索'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('こころ'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: priceField(), matching: find.text('1980')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: totalPagesField(), matching: find.text('326')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.widgetWithText(TextFormField, 'タイトル *'),
        matching: find.text('こころ'),
      ),
      findsOneWidget,
    );
  });

  group('登録時の購入情報', () {
    Finder recordSwitch() => find.widgetWithText(SwitchListTile, '購入情報も記録する');

    testWidgets('スイッチを入れなければ購入情報は保存しない', (WidgetTester tester) async {
      await pumpForm(tester);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'タイトル *'),
        'こころ',
      );
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(booksNotifier.added, hasLength(1));
      expect(purchaseRepository.purchases, isEmpty);
    });

    testWidgets('スイッチを入れると本の価格を支払額の初期値にし、登録した本に購入情報を付ける', (
      WidgetTester tester,
    ) async {
      await pumpForm(tester);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'タイトル *'),
        'こころ',
      );
      await tester.enterText(priceField(), '1980');
      await tester.tap(recordSwitch());
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.widgetWithText(TextFormField, '支払額'),
          matching: find.text('1980'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(ChoiceChip, '電子書籍'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Kindle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      final purchase = purchaseRepository.purchases.single;
      expect(purchase.bookId, 'new-book');
      expect(purchase.format, BookFormat.ebook);
      expect(purchase.platform, BookPlatform.kindle);
      expect(purchase.price, 1980);
      expect(purchase.purchasedAt, isNotNull);
    });

    testWidgets('本の価格が支払額に入っていても、読み放題を選ぶと 0 にする', (WidgetTester tester) async {
      await pumpForm(tester);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'タイトル *'),
        'こころ',
      );
      await tester.enterText(priceField(), '1980');
      await tester.tap(recordSwitch());
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, '電子書籍'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Kindle+'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      final purchase = purchaseRepository.purchases.single;
      expect(purchase.subscription, SubscriptionService.kindlePlus);
      expect(purchase.price, 0);
      // 本の価格（定価）は変えない
      expect(booksNotifier.added.single.price, 1980);
    });

    testWidgets('未購入の本では購入情報の欄を出さない', (WidgetTester tester) async {
      await pumpForm(tester);

      await tester.tap(find.text('未購入'));
      await tester.pumpAndSettle();

      expect(recordSwitch(), findsNothing);
    });

    testWidgets('編集時は登録用のスイッチではなく、保存済みの購入情報の一覧を出す', (
      WidgetTester tester,
    ) async {
      purchaseRepository.purchases.add(
        PurchaseInfo.fromDraft(
          id: 1,
          bookId: 'x',
          draft: const PurchaseInfoDraft(
            format: BookFormat.ebook,
            platform: BookPlatform.kindle,
          ),
        ),
      );
      await pumpForm(
        tester,
        book: Book(
          id: 'x',
          title: 'こころ',
          author: '',
          status: ReadingStatus.tsundoku,
          createdAt: DateTime(2026),
        ),
      );

      expect(recordSwitch(), findsNothing);
      expect(find.text('購入情報'), findsOneWidget);
      expect(find.text('電子書籍（Kindle）'), findsOneWidget);
      expect(find.byTooltip('購入情報を追加'), findsOneWidget);
    });
  });

  group('出版社', () {
    Finder publisherField() => find.widgetWithText(TextFormField, '出版社');

    testWidgets('入力した出版社で登録する（前後の空白は除く）', (WidgetTester tester) async {
      await pumpForm(tester);
      await tester.enterText(find.widgetWithText(TextFormField, 'タイトル *'), '本');
      await tester.enterText(publisherField(), ' 新潮社 ');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(booksNotifier.added.single.publisher, '新潮社');
    });

    testWidgets('空のままでも登録できる', (WidgetTester tester) async {
      await pumpForm(tester);
      await tester.enterText(find.widgetWithText(TextFormField, 'タイトル *'), '本');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(booksNotifier.added.single.publisher, isNull);
    });

    testWidgets('書籍検索で選んだ本の出版社が入る', (WidgetTester tester) async {
      await pumpForm(tester);
      await tester.tap(find.byTooltip('書籍を検索'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('こころ'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: publisherField(), matching: find.text('岩波書店')),
        findsOneWidget,
      );
    });

    testWidgets('編集では今の出版社が入っていて、空にすると消える', (WidgetTester tester) async {
      await pumpForm(
        tester,
        book: Book(
          id: 'x',
          title: 'こころ',
          author: '',
          publisher: '岩波書店',
          status: ReadingStatus.tsundoku,
          createdAt: DateTime(2026),
        ),
      );
      expect(
        find.descendant(of: publisherField(), matching: find.text('岩波書店')),
        findsOneWidget,
      );

      await tester.enterText(publisherField(), '');
      await tester.tap(find.text('更新'));
      await tester.pumpAndSettle();

      expect(booksNotifier.updated.single.publisher, isNull);
    });
  });

  group('シリーズ名・巻数', () {
    Finder seriesField() => find.widgetWithText(TextFormField, 'シリーズ名');
    Finder volumeField() => find.widgetWithText(TextFormField, '巻数');

    testWidgets('入力したシリーズ名・巻数で登録する（空白は除き、空なら未入力）', (WidgetTester tester) async {
      await pumpForm(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'タイトル *'),
        'ONE PIECE 107',
      );
      await tester.enterText(seriesField(), '  ONE PIECE ');
      await tester.enterText(volumeField(), '107');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(booksNotifier.added.single.seriesTitle, 'ONE PIECE');
      expect(booksNotifier.added.single.volumeNumber, 107);
    });

    testWidgets('巻数が数でなければエラーを出して保存しない', (WidgetTester tester) async {
      await pumpForm(tester);
      await tester.enterText(find.widgetWithText(TextFormField, 'タイトル *'), '本');
      await tester.enterText(volumeField(), '1.2.3');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(find.text('巻数は0以上の数で入力してください'), findsOneWidget);
      expect(booksNotifier.added, isEmpty);
    });

    testWidgets('書籍検索で選んだ本のタイトルからシリーズ名・巻数を推測して入れる', (
      WidgetTester tester,
    ) async {
      _searchResults = const [
        BookSearchResult(title: '進撃の巨人(34)', authors: '諫山創'),
      ];
      await pumpForm(tester);

      await tester.tap(find.byTooltip('書籍を検索'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('進撃の巨人(34)'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: seriesField(), matching: find.text('進撃の巨人')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: volumeField(), matching: find.text('34')),
        findsOneWidget,
      );
    });

    testWidgets('推測できないタイトルでも、seriesInfo の巻数があれば巻数だけ入れる', (
      WidgetTester tester,
    ) async {
      _searchResults = const [
        BookSearchResult(title: 'こころ', authors: '夏目漱石', seriesVolume: 2),
      ];
      await pumpForm(tester);

      await tester.tap(find.byTooltip('書籍を検索'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('こころ'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: volumeField(), matching: find.text('2')),
        findsOneWidget,
      );
      expect(
        tester.widget<TextFormField>(seriesField()).controller?.text,
        isEmpty,
      );
    });

    testWidgets('編集時は今のシリーズ名・巻数（小数を含む）を表示する', (WidgetTester tester) async {
      await pumpForm(
        tester,
        book: Book(
          id: 'x',
          title: '外伝',
          author: '',
          status: ReadingStatus.tsundoku,
          createdAt: DateTime(2026),
          seriesTitle: 'とある魔術の禁書目録',
          volumeNumber: 22.5,
        ),
      );

      expect(
        find.descendant(of: seriesField(), matching: find.text('とある魔術の禁書目録')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: volumeField(), matching: find.text('22.5')),
        findsOneWidget,
      );
    });
  });

  group('バーコードの読み取り', () {
    testWidgets('読み取った ISBN で検索し、選んだ本の情報を入れる', (WidgetTester tester) async {
      _scannedIsbn = '9784101010137';
      _searchResults = const [
        BookSearchResult(
          title: 'こころ',
          authors: '夏目漱石',
          isbn: '9784101010137',
          pageCount: 326,
        ),
      ];
      await pumpForm(tester);

      await tester.tap(find.byTooltip('バーコードを読み取る'));
      await tester.pumpAndSettle();

      expect(_searchedQueries, ['9784101010137']);
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.widgetWithText(TextField, '9784101010137'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('ISBN: 9784101010137'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(TextFormField, 'こころ'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '夏目漱石'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '326'), findsOneWidget);
    });

    testWidgets('検索で本を選ばなくても、ISBN は入力欄に残る', (WidgetTester tester) async {
      _scannedIsbn = '9784101010137';
      _searchResults = const [];
      await pumpForm(tester);

      await tester.tap(find.byTooltip('バーコードを読み取る'));
      await tester.pumpAndSettle();
      expect(find.text('検索結果がありません'), findsOneWidget);
      Navigator.of(tester.element(find.byType(BottomSheet))).pop();
      await tester.pumpAndSettle();

      expect(
        find.widgetWithText(TextFormField, '9784101010137'),
        findsOneWidget,
      );
    });

    testWidgets('読み取りをやめたら何もしない', (WidgetTester tester) async {
      await pumpForm(tester);

      await tester.tap(find.byTooltip('バーコードを読み取る'));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsNothing);
      expect(_searchedQueries, isEmpty);
    });

    testWidgets('編集のときはボタンを出さない', (WidgetTester tester) async {
      await pumpForm(
        tester,
        book: Book(
          id: 'b1',
          title: 'こころ',
          author: '',
          status: ReadingStatus.tsundoku,
          createdAt: DateTime(2026),
        ),
      );

      expect(find.byTooltip('バーコードを読み取る'), findsNothing);
    });
  });

  group('表紙の写真', () {
    Finder preview() => find.byType(CoverPhotoImage);
    Book bookWith({String? coverImage, String? coverUrl}) => Book(
      id: 'x',
      title: 'こころ',
      author: '',
      status: ReadingStatus.tsundoku,
      createdAt: DateTime(2026),
      coverImage: coverImage,
      coverUrl: coverUrl,
    );

    testWidgets('撮った写真を表紙にして登録する（アプリのフォルダに写してから付ける）', (tester) async {
      coverPicker.photo = '/tmp/cropped.jpg';
      await pumpForm(tester);

      expect(preview(), findsNothing);
      expect(find.text('表紙の写真を外す'), findsNothing);
      await tester.tap(find.text('表紙を撮る'));
      await tester.pumpAndSettle();
      expect(preview(), findsOneWidget);
      expect(find.text('表紙の写真を外す'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'タイトル *'),
        'こころ',
      );
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(bookRepository.savedFrom, ['/tmp/cropped.jpg']);
      expect(booksNotifier.coverImages, ['cover-1.jpg']);
    });

    testWidgets('写真ライブラリから選んだ写真に変えられる', (tester) async {
      coverPicker.library = '/tmp/library.jpg';
      await pumpForm(tester, book: bookWith(coverImage: 'old.jpg'));

      await tester.tap(find.text('写真から選ぶ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('更新'));
      await tester.pumpAndSettle();

      expect(bookRepository.savedFrom, ['/tmp/library.jpg']);
      expect(booksNotifier.coverImages, ['cover-1.jpg']);
    });

    testWidgets('撮るのをやめたら何も変えない', (tester) async {
      await pumpForm(tester);

      await tester.tap(find.text('表紙を撮る'));
      await tester.pumpAndSettle();

      expect(preview(), findsNothing);
    });

    testWidgets('編集: 付けている写真を出し、そのままなら写し直さない', (tester) async {
      await pumpForm(tester, book: bookWith(coverImage: 'old.jpg'));

      expect(preview(), findsOneWidget);
      await tester.tap(find.text('更新'));
      await tester.pumpAndSettle();

      expect(bookRepository.savedFrom, isEmpty);
      expect(booksNotifier.coverImages, ['old.jpg']);
    });

    testWidgets('編集: 写真を外すと、表紙の写真なしで更新する（URL は残す）', (tester) async {
      await pumpForm(
        tester,
        book: bookWith(coverImage: 'old.jpg', coverUrl: 'https://x/c.jpg'),
      );

      await tester.tap(find.text('表紙の写真を外す'));
      await tester.pumpAndSettle();
      expect(preview(), findsNothing);
      await tester.tap(find.text('更新'));
      await tester.pumpAndSettle();

      expect(booksNotifier.coverImages, [null]);
      expect(booksNotifier.updated.single.coverUrl, 'https://x/c.jpg');
    });

    testWidgets('カメラが許可されていなければ、設定を変えるよう伝える', (tester) async {
      coverPicker.error = PlatformException(code: 'camera_access_denied');
      await pumpForm(tester);

      await tester.tap(find.text('表紙を撮る'));
      await tester.pumpAndSettle();

      expect(find.textContaining('カメラの使用が許可されていません'), findsOneWidget);
      expect(preview(), findsNothing);
    });
  });
}
