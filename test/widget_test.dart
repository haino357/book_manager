import 'dart:async';

import 'package:book_manager/main.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/providers/auto_reading_log_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/package_info_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/providers/url_launcher_provider.dart';
import 'package:book_manager/screens/book_form_screen.dart';
import 'package:book_manager/utils/app_urls.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// テスト用の設定の保存先（setUp で空の状態から作り直す）
late SharedPreferences _preferences;

/// テスト用のProviderScope（実DBやプラットフォームAPIに依存しない）
ProviderScope createTestApp({
  UrlLauncher? urlLauncher,
  List<Book> books = const [],
}) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(_preferences),
      booksProvider.overrideWith(() => _FakeBooksNotifier(books)),
      packageInfoProvider.overrideWith((ref) async {
        return PackageInfo(
          appName: 'Tsundoku',
          packageName: 'com.example.book_manager',
          version: '1.0.0',
          buildNumber: '1',
        );
      }),
      urlLauncherProvider.overrideWithValue(urlLauncher ?? (uri) async => true),
    ],
    child: const BookManagerApp(),
  );
}

/// テスト用のBooksNotifier（渡した本を返す。DBに触れない）
class _FakeBooksNotifier extends BooksNotifier {
  _FakeBooksNotifier(this._books);
  final List<Book> _books;

  @override
  Future<List<Book>> build() async {
    return _books;
  }
}

/// 設定画面の全項目が収まるよう、テスト画面を縦長にする
void useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(500, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// アプリ全体の MaterialApp
MaterialApp _materialApp(WidgetTester tester) {
  return tester.widget<MaterialApp>(find.byType(MaterialApp).first);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    // 使い方は見終えた状態から始める（使い方のテストは別に用意する）
    SharedPreferences.setMockInitialValues({'tutorial_seen': true});
    _preferences = await SharedPreferences.getInstance();
    // スマホの広さで動かす（広い画面は test/screens/adaptive_layout_test.dart で確かめる）
    TestWidgetsFlutterBinding.instance.platformDispatcher.views.first
      ..physicalSize = const Size(500, 800)
      ..devicePixelRatio = 1;
  });
  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.views.first
      ..resetPhysicalSize()
      ..resetDevicePixelRatio();
  });

  group('使い方（チュートリアル）', () {
    Future<void> firstLaunch(
      WidgetTester tester, {
      List<Book> books = const [],
    }) async {
      SharedPreferences.setMockInitialValues({});
      _preferences = await SharedPreferences.getInstance();
      await tester.pumpWidget(createTestApp(books: books));
      await tester.pumpAndSettle();
    }

    testWidgets('初めて起動したら使い方を出し、最後まで進めて「はじめる」で本棚に移る', (tester) async {
      await firstLaunch(tester);

      expect(find.text('Tsundoku へようこそ'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.text('次へ'));
        await tester.pumpAndSettle();
      }
      expect(find.text('データはこの端末の中に'), findsOneWidget);
      expect(find.text('スキップ').hitTestable(), findsNothing);

      await tester.tap(find.text('はじめる'));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(_preferences.getBool('tutorial_seen'), isTrue);
    });

    testWidgets('ステータスのページでは4つのステータスを順に並べる', (tester) async {
      await firstLaunch(tester);
      await tester.tap(find.text('次へ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('次へ'));
      await tester.pumpAndSettle();

      expect(find.text('4つのステータスで管理'), findsOneWidget);
      for (final name in ['未購入', '積読', '読書中', '読了']) {
        expect(find.text(name), findsOneWidget);
      }
    });

    testWidgets('「スキップ」でも見終えたことになり、次からは出さない', (tester) async {
      await firstLaunch(tester);

      await tester.tap(find.text('スキップ'));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(createTestApp());
      await tester.pumpAndSettle();
      expect(find.text('Tsundoku へようこそ'), findsNothing);
    });

    testWidgets('この機能より前から使っている人（本がある）には出さない', (tester) async {
      await firstLaunch(
        tester,
        books: [
          Book(
            id: 'b1',
            title: 'こころ',
            author: '',
            status: ReadingStatus.tsundoku,
            createdAt: DateTime(2026),
          ),
        ],
      );

      expect(find.text('Tsundoku へようこそ'), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(_preferences.getBool('tutorial_seen'), isTrue);
    });

    testWidgets('設定の「使い方を見る」から何度でも開け、「スキップ」で設定に戻る', (tester) async {
      useTallSurface(tester);
      await tester.pumpWidget(createTestApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('設定'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('使い方を見る'));
      await tester.pumpAndSettle();
      expect(find.text('Tsundoku へようこそ'), findsOneWidget);

      await tester.tap(find.text('スキップ'));
      await tester.pumpAndSettle();
      expect(find.text('使い方を見る'), findsOneWidget);
    });
  });

  testWidgets('App loads with home screen', (WidgetTester tester) async {
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    // アプリタイトルが表示されることを確認
    expect(find.text('Tsundoku'), findsOneWidget);
  });

  testWidgets('Navigation bar displays all tab labels', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    // ナビゲーションバーのラベルが表示されることを確認
    expect(find.text('本棚'), findsOneWidget);
    expect(find.text('カレンダー'), findsOneWidget);
    expect(find.text('統計'), findsOneWidget);
    expect(find.text('設定'), findsOneWidget);
    // 本の追加はナビゲーションではなく本棚のボタンから行う
    expect(find.text('追加'), findsNothing);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).destinations,
      hasLength(4),
    );
  });

  testWidgets('カレンダーのタブで読書カレンダーを表示し、戻るボタンは出さない', (WidgetTester tester) async {
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('カレンダー'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, '読書カレンダー'), findsOneWidget);
    expect(find.text('記録する'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
    // 本棚の追加ボタンは本棚のタブでだけ表示する
    expect(find.byTooltip('本を追加'), findsNothing);
  });

  testWidgets('自動記録のバナーは、タブを移ったり別の画面を開いたりすると消える', (WidgetTester tester) async {
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(NavigationBar)),
    );
    void logged() {
      container
          .read(autoReadingLogEventProvider.notifier)
          .state = AutoReadingLogEvent([
        ReadingLog(
          id: 1,
          date: DateTime(2026, 12, 18),
          bookId: 'b',
          createdAt: DateTime(2026, 12, 18),
          source: ReadingLogSource.auto,
        ),
      ]);
    }

    final banner = find.text('12/18の読書をカレンダーに記録しました');

    logged();
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    await tester.tap(find.text('カレンダー'));
    await tester.pumpAndSettle();
    expect(banner, findsNothing);

    // アプリの Navigator で別の画面を開く
    logged();
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    unawaited(
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('別の画面')),
            ),
          ),
    );
    await tester.pumpAndSettle();
    expect(find.text('別の画面'), findsOneWidget);
    expect(banner, findsNothing);
  });

  testWidgets('本棚の右上にカレンダーのボタンは出さない', (WidgetTester tester) async {
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    expect(find.byTooltip('読書カレンダー'), findsNothing);
  });

  testWidgets('Tapping statistics tab shows statistics screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    // 統計タブをタップ
    await tester.tap(find.text('統計'));
    await tester.pumpAndSettle();

    // 統計画面のAppBarタイトルが表示されることを確認
    expect(find.widgetWithText(AppBar, '統計'), findsOneWidget);
  });

  testWidgets('Tapping settings tab shows settings screen', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    // 設定タブをタップ
    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();

    // 設定画面の内容が表示されることを確認
    expect(find.widgetWithText(AppBar, '設定'), findsOneWidget);
    // バージョンが表示されていることを確認（テストは開発用として動く）
    expect(find.text('バージョン'), findsOneWidget);
    expect(find.text('1.0.0（開発用）'), findsOneWidget);
  });

  testWidgets('Tapping add button navigates to BookFormScreen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    // 本棚の追加ボタンをタップ
    await tester.tap(find.byTooltip('本を追加'));
    await tester.pumpAndSettle();

    // BookFormScreenに遷移したことを確認
    expect(find.byType(BookFormScreen), findsOneWidget);
  });

  testWidgets('Tab state is preserved when switching tabs', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    // 検索バーにテキストを入力
    final searchField = find.byType(TextField);
    await tester.enterText(searchField, 'テスト検索');
    await tester.pumpAndSettle();

    // 設定タブに切り替え
    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();

    // 本棚タブに戻る
    await tester.tap(find.text('本棚'));
    await tester.pumpAndSettle();

    // 検索テキストが保持されていることを確認
    final textField = tester.widget<TextField>(find.byType(TextField).first);
    expect(textField.controller?.text, 'テスト検索');
  });

  testWidgets('Tapping privacy policy opens its URL', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    final openedUris = <Uri>[];
    await tester.pumpWidget(
      createTestApp(
        urlLauncher: (uri) async {
          openedUris.add(uri);
          return true;
        },
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('プライバシーポリシー'));
    await tester.pumpAndSettle();

    expect(openedUris, [AppUrls.privacyPolicy]);
  });

  testWidgets('Tapping terms of service opens its URL', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    final openedUris = <Uri>[];
    await tester.pumpWidget(
      createTestApp(
        urlLauncher: (uri) async {
          openedUris.add(uri);
          return true;
        },
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('利用規約'));
    await tester.pumpAndSettle();

    expect(openedUris, [AppUrls.termsOfService]);
  });

  testWidgets('Shows a message when the URL cannot be opened', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    await tester.pumpWidget(createTestApp(urlLauncher: (uri) async => false));
    await tester.pumpAndSettle();

    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('お問い合わせ'));
    await tester.pumpAndSettle();

    expect(find.text('お問い合わせを開けませんでした'), findsOneWidget);
  });

  testWidgets('Tapping license opens the license page', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ライセンス'));
    await tester.pumpAndSettle();

    expect(find.byType(LicensePage), findsOneWidget);
  });

  testWidgets('アプリ名はタイトルに短い名前、設定画面に正式名称を表示する', (WidgetTester tester) async {
    useTallSurface(tester);
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    expect(find.text('Tsundoku'), findsOneWidget);
    expect(_materialApp(tester).title, 'Tsundoku');

    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();

    expect(find.text('Tsundoku - 積読・読書記録'), findsOneWidget);
  });

  group('ダークモード', () {
    testWidgets('初期状態はシステム設定に合わせる', (WidgetTester tester) async {
      await tester.pumpWidget(createTestApp());
      await tester.pumpAndSettle();

      expect(_materialApp(tester).themeMode, ThemeMode.system);
      expect(_materialApp(tester).darkTheme?.brightness, Brightness.dark);
    });

    testWidgets('設定画面でダークを選ぶと切り替わり、保存される', (WidgetTester tester) async {
      useTallSurface(tester);
      await tester.pumpWidget(createTestApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('設定'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ダーク'));
      await tester.pumpAndSettle();

      expect(_materialApp(tester).themeMode, ThemeMode.dark);
      expect(_preferences.getString('theme_mode'), 'dark');

      await tester.tap(find.text('ライト'));
      await tester.pumpAndSettle();

      expect(_materialApp(tester).themeMode, ThemeMode.light);
      expect(_preferences.getString('theme_mode'), 'light');
    });

    testWidgets('保存したテーマで起動する', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'theme_mode': 'dark',
        'tutorial_seen': true,
      });
      _preferences = await SharedPreferences.getInstance();

      await tester.pumpWidget(createTestApp());
      await tester.pumpAndSettle();

      expect(_materialApp(tester).themeMode, ThemeMode.dark);
    });

    testWidgets('保存値が不正ならシステム設定に合わせる', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'theme_mode': 'unknown',
        'tutorial_seen': true,
      });
      _preferences = await SharedPreferences.getInstance();

      await tester.pumpWidget(createTestApp());
      await tester.pumpAndSettle();

      expect(_materialApp(tester).themeMode, ThemeMode.system);
    });

    testWidgets('ダークでも各タブがエラーなく表示できる', (WidgetTester tester) async {
      useTallSurface(tester);
      SharedPreferences.setMockInitialValues({
        'theme_mode': 'dark',
        'tutorial_seen': true,
      });
      _preferences = await SharedPreferences.getInstance();

      await tester.pumpWidget(createTestApp());
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.text('Tsundoku'))).brightness,
        Brightness.dark,
      );

      for (final tab in ['統計', '設定', '本棚']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  });
}
