import 'package:book_manager/main.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/package_info_provider.dart';
import 'package:book_manager/providers/url_launcher_provider.dart';
import 'package:book_manager/screens/book_form_screen.dart';
import 'package:book_manager/utils/app_urls.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// テスト用のProviderScope（実DBやプラットフォームAPIに依存しない）
ProviderScope createTestApp({UrlLauncher? urlLauncher}) {
  return ProviderScope(
    overrides: [
      booksProvider.overrideWith(() => _FakeBooksNotifier()),
      packageInfoProvider.overrideWith((ref) async {
        return PackageInfo(
          appName: '読書管理',
          packageName: 'com.example.book_manager',
          version: '1.0.0',
          buildNumber: '1',
        );
      }),
      urlLauncherProvider.overrideWithValue(
        urlLauncher ?? (uri) async => true,
      ),
    ],
    child: const BookManagerApp(),
  );
}

/// テスト用のBooksNotifier（空のリストを返す）
class _FakeBooksNotifier extends BooksNotifier {
  @override
  Future<List<Book>> build() async {
    return [];
  }
}

/// 設定画面の全項目が収まるよう、テスト画面を縦長にする
void useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('App loads with home screen', (WidgetTester tester) async {
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    // アプリタイトルが表示されることを確認
    expect(find.text('読書管理'), findsOneWidget);
  });

  testWidgets('Navigation bar displays all tab labels',
      (WidgetTester tester) async {
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    // ナビゲーションバーのラベルが表示されることを確認
    expect(find.text('本棚'), findsOneWidget);
    expect(find.text('統計'), findsOneWidget);
    expect(find.text('追加'), findsOneWidget);
    expect(find.text('設定'), findsOneWidget);
  });

  testWidgets('Tapping statistics tab shows statistics screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    // 統計タブをタップ
    await tester.tap(find.text('統計'));
    await tester.pumpAndSettle();

    // 統計画面のAppBarタイトルが表示されることを確認
    expect(find.widgetWithText(AppBar, '統計'), findsOneWidget);
  });

  testWidgets('Tapping settings tab shows settings screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    // 設定タブをタップ
    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();

    // 設定画面の内容が表示されることを確認
    expect(find.widgetWithText(AppBar, '設定'), findsOneWidget);
    // バージョンが表示されていることを確認
    expect(find.text('バージョン'), findsOneWidget);
    expect(find.text('1.0.0'), findsOneWidget);
  });

  testWidgets('Tapping add button navigates to BookFormScreen',
      (WidgetTester tester) async {
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    // 追加ボタンをタップ
    await tester.tap(find.text('追加'));
    await tester.pumpAndSettle();

    // BookFormScreenに遷移したことを確認
    expect(find.byType(BookFormScreen), findsOneWidget);
  });

  testWidgets('Tab state is preserved when switching tabs',
      (WidgetTester tester) async {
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
    final textField =
        tester.widget<TextField>(find.byType(TextField).first);
    expect(textField.controller?.text, 'テスト検索');
  });

  testWidgets('Tapping privacy policy opens its URL',
      (WidgetTester tester) async {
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

  testWidgets('Tapping terms of service opens its URL',
      (WidgetTester tester) async {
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

  testWidgets('Shows a message when the URL cannot be opened',
      (WidgetTester tester) async {
    useTallSurface(tester);
    await tester.pumpWidget(
      createTestApp(urlLauncher: (uri) async => false),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('お問い合わせ'));
    await tester.pumpAndSettle();

    expect(find.text('お問い合わせを開けませんでした'), findsOneWidget);
  });

  testWidgets('Tapping license opens the license page',
      (WidgetTester tester) async {
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ライセンス'));
    await tester.pumpAndSettle();

    expect(find.byType(LicensePage), findsOneWidget);
  });
}
