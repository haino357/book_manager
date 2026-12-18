import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/markdown_export_provider.dart';
import 'package:book_manager/providers/markdown_template_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/screens/markdown_template_screen.dart';
import 'package:book_manager/services/markdown_export_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// DB に触れず、決まった本を返すサービス
class _FakeMarkdownService extends MarkdownExportService {
  _FakeMarkdownService({this.books = const []});

  final List<Book> books;

  @override
  Future<List<MarkdownBookEntry>> loadEntries() async => [
    for (final book in books) MarkdownBookEntry(book: book),
  ];
}

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  Map<String, Object> preferences = const {},
  List<Book> books = const [],
}) async {
  tester.view
    ..physicalSize = const Size(800, 1800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(preferences);
  final sharedPreferences = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sharedPreferences),
      markdownExportServiceProvider.overrideWithValue(
        _FakeMarkdownService(books: books),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => const MarkdownTemplateScreen(),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return container;
}

Finder _field() => find.byType(TextField);

TextButton _saveButton(WidgetTester tester) =>
    tester.widget<TextButton>(find.widgetWithText(TextButton, '保存'));

void main() {
  testWidgets('保存した設定を表示し、変えるまで保存できない', (WidgetTester tester) async {
    await _pump(
      tester,
      preferences: {
        'markdown_template_enabled': true,
        'markdown_template': '# {{title}}',
      },
    );

    expect(find.text('# {{title}}'), findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isTrue,
    );
    expect(_saveButton(tester).onPressed, isNull);
  });

  testWidgets('書いて保存すると、端末に保存して書き出しに使う', (WidgetTester tester) async {
    final container = await _pump(tester);

    await tester.tap(find.byType(SwitchListTile));
    await tester.enterText(_field(), '# {{title}}\n');
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, '保存'));
    await tester.pumpAndSettle();

    expect(find.text('テンプレートを保存しました'), findsOneWidget);
    final settings = container.read(markdownTemplateProvider);
    expect(settings.enabled, isTrue);
    expect(settings.template, '# {{title}}\n');
    expect(settings.activeTemplate, isNotNull);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('markdown_template'), '# {{title}}\n');
    expect(preferences.getBool('markdown_template_enabled'), isTrue);
  });

  testWidgets('書き方の誤りがあれば行番号を出し、保存できない', (WidgetTester tester) async {
    await _pump(tester);

    await tester.enterText(_field(), '# {{title}}\n{{#memos}}\n{{content}}');
    await tester.pump();

    expect(
      find.text('2行目: {{#memos}} に対応する {{/memos}} がありません'),
      findsOneWidget,
    );
    expect(_saveButton(tester).onPressed, isNull);
  });

  testWidgets('オンでテンプレートが空なら保存できない', (WidgetTester tester) async {
    await _pump(tester);

    await tester.tap(find.byType(SwitchListTile));
    await tester.pump();

    expect(find.text('テンプレートを入力してください'), findsOneWidget);
    expect(_saveButton(tester).onPressed, isNull);
  });

  testWidgets('使えない項目は、空になることを伝える（保存はできる）', (WidgetTester tester) async {
    await _pump(tester);

    await tester.enterText(_field(), '{{title}} {{titel}}');
    await tester.pump();

    expect(find.text('使えない項目があります（空になります）: titel'), findsOneWidget);
    expect(_saveButton(tester).onPressed, isNotNull);
  });

  testWidgets('標準のテンプレートを入れられる（入力があれば確かめる）', (WidgetTester tester) async {
    await _pump(tester);

    await tester.tap(find.text('標準のテンプレートを入れる'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(_field()).controller!.text,
      MarkdownExportService.defaultTemplate,
    );

    await tester.tap(find.text('標準のテンプレートを入れる'));
    await tester.pumpAndSettle();
    expect(find.text('今のテンプレートを標準のテンプレートに置き換えますか？'), findsOneWidget);
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
  });

  testWidgets('項目を押すと、入力欄に入る', (WidgetTester tester) async {
    await _pump(tester);

    await tester.tap(find.text('使える項目（押すと入力欄に入ります）'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('{{author}}'));
    await tester.pump();

    expect(tester.widget<TextField>(_field()).controller!.text, '{{author}}');
  });

  testWidgets('プレビューで、登録した最初の本に当てはめた結果を見られる', (WidgetTester tester) async {
    await _pump(
      tester,
      books: [
        Book(
          id: 'a',
          title: '三四郎',
          author: '夏目漱石',
          status: ReadingStatus.tsundoku,
          createdAt: DateTime(2026),
        ),
      ],
    );

    await tester.enterText(_field(), '# {{title}}（{{author}}）');
    await tester.pump();
    await tester.tap(find.text('プレビュー'));
    await tester.pumpAndSettle();

    expect(find.text('# 三四郎（夏目漱石）'), findsOneWidget);
    expect(find.text('登録した本が無いため、見本の本で表示しています'), findsNothing);
  });

  testWidgets('本が無ければ、見本の本でプレビューする', (WidgetTester tester) async {
    await _pump(tester);

    await tester.enterText(_field(), '# {{title}}');
    await tester.pump();
    await tester.tap(find.text('プレビュー'));
    await tester.pumpAndSettle();

    expect(find.text('# こころ'), findsOneWidget);
    expect(find.text('登録した本が無いため、見本の本で表示しています'), findsOneWidget);
  });

  testWidgets('保存せずに戻ろうとしたら、破棄してよいか確かめる', (WidgetTester tester) async {
    await _pump(tester);

    await tester.enterText(_field(), '# {{title}}');
    await tester.pump();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('変更を破棄しますか？'), findsOneWidget);

    await tester.tap(find.text('破棄する'));
    await tester.pumpAndSettle();
    expect(find.byType(MarkdownTemplateScreen), findsNothing);
  });
}
