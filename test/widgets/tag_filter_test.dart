import 'package:book_manager/models/tag.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/repositories/tag_repository.dart';
import 'package:book_manager/widgets/tag_filter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeTagsNotifier extends TagsNotifier {
  _FakeTagsNotifier(this._tags);
  final List<TagWithBookCount> _tags;

  @override
  Future<List<TagWithBookCount>> build() async => _tags;
}

/// 名前順のタグ（冊数は [counts] の順。ID は 1 から）
List<TagWithBookCount> _tags(List<(String, int)> counts) => [
  for (final (i, (name, count)) in counts.indexed)
    (
      tag: Tag(id: i + 1, name: name, createdAt: DateTime(2026)),
      bookCount: count,
    ),
];

final _manyTags = _tags([
  ('AI', 5),
  ('Flutter', 12),
  ('SF', 3),
  ('ビジネス', 4),
  ('ミステリー', 2),
  ('技術書', 32),
  ('小説', 18),
  ('漫画', 6),
  ('歴史', 1),
  ('未分類', 0),
]);

late SharedPreferences _preferences;
late ProviderContainer _container;

Future<void> _pump(WidgetTester tester, List<TagWithBookCount> tags) async {
  // シートの一覧が一度に見えるよう、縦に長い画面にする
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(_preferences),
      tagsProvider.overrideWith(() => _FakeTagsNotifier(tags)),
    ],
  );
  addTearDown(_container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: _container,
      child: const MaterialApp(
        home: Scaffold(
          body: Column(children: [TagFilterButton(), TagFilter()]),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 使用中のタグのチップ
Finder _chip(String name) => find.widgetWithText(InputChip, name);

Finder _inSheet(Finder finder) =>
    find.descendant(of: find.byType(TagFilterSheet), matching: finder);

/// タグボタンからシートを開く
Future<void> _openSheet(WidgetTester tester) async {
  await tester.tap(find.byType(TagFilterButton));
  await tester.pumpAndSettle();
}

/// シートの一覧を、タグ [name] の行が見えるまでスクロールする
Future<void> _scrollSheetTo(WidgetTester tester, String name) async {
  await tester.scrollUntilVisible(
    _inSheet(find.text(name)),
    100,
    scrollable: _inSheet(find.byType(Scrollable)).last,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    _preferences = await SharedPreferences.getInstance();
  });

  testWidgets('タグが1つも無ければ、ボタンもチップも出さない', (WidgetTester tester) async {
    await _pump(tester, const []);

    expect(find.byType(IconButton), findsNothing);
    expect(find.byType(InputChip), findsNothing);
  });

  testWidgets('絞り込んでいないときはタグのチップを出さず、高さも取らない', (WidgetTester tester) async {
    await _pump(tester, _manyTags);

    expect(find.byType(InputChip), findsNothing);
    expect(tester.getSize(find.byType(TagFilter)).height, 0);
    expect(find.byTooltip('タグで絞り込む'), findsOneWidget);
    expect(find.byIcon(Icons.sell_outlined), findsOneWidget);
    expect(find.byType(Badge), findsNothing);
  });

  testWidgets('シートで選ぶとそのタグのチップだけが出て、ボタンに印が付く', (WidgetTester tester) async {
    await _pump(tester, _manyTags);
    await _openSheet(tester);
    await tester.tap(_inSheet(find.text('小説')));
    await tester.pumpAndSettle();

    expect(_container.read(selectedTagFilterProvider), 7);
    expect(_preferences.getStringList('recent_filter_tag_ids'), ['7']);
    expect(find.byType(InputChip), findsOneWidget);
    expect(_chip('小説'), findsOneWidget);
    expect(find.byTooltip('タグで絞り込む（「小説」で絞り込み中）'), findsOneWidget);
    expect(find.byType(Badge), findsOneWidget);
  });

  testWidgets('チップの ✕ で絞り込みを解除し、チップが消える', (WidgetTester tester) async {
    await _pump(tester, _manyTags);
    _container.read(selectedTagFilterProvider.notifier).state = 7;
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('タグの絞り込みを解除'));
    await tester.pumpAndSettle();

    expect(_container.read(selectedTagFilterProvider), isNull);
    expect(find.byType(InputChip), findsNothing);
    expect(find.byType(TagFilterSheet), findsNothing);
  });

  testWidgets('チップ本体のタップでシートを開き、別のタグに変えられる', (WidgetTester tester) async {
    await _pump(tester, _manyTags);
    _container.read(selectedTagFilterProvider.notifier).state = 7;
    await tester.pumpAndSettle();

    await tester.tap(find.text('小説'));
    await tester.pumpAndSettle();
    expect(find.byType(TagFilterSheet), findsOneWidget);
    await tester.tap(_inSheet(find.text('漫画')));
    await tester.pumpAndSettle();

    expect(_container.read(selectedTagFilterProvider), 8);
    expect(find.byType(InputChip), findsOneWidget);
    expect(_chip('漫画'), findsOneWidget);
  });

  testWidgets('長いタグ名は省略し、文字を大きくしても ✕ が画面の外に出ない', (WidgetTester tester) async {
    await _pump(tester, _tags([('とても長い名前のタグ' * 5, 1)]));
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    _container.read(selectedTagFilterProvider.notifier).state = 1;
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(find.byTooltip('タグの絞り込みを解除')).right,
      lessThanOrEqualTo(320),
    );
    await tester.tap(find.byTooltip('タグの絞り込みを解除'));
    await tester.pumpAndSettle();
    expect(_container.read(selectedTagFilterProvider), isNull);
  });

  testWidgets('シートの検索で一覧が絞られ、一致しなければその旨を出す', (WidgetTester tester) async {
    await _pump(tester, _manyTags);
    await _openSheet(tester);

    expect(_inSheet(find.text('すべてのタグ（名前順）')), findsOneWidget);
    expect(_inSheet(find.text('最近使ったタグ')), findsNothing);
    await _scrollSheetTo(tester, '未分類');
    expect(_inSheet(find.text('未分類')), findsOneWidget);

    await tester.enterText(_inSheet(find.byType(TextField)), 'みすて');
    await tester.pumpAndSettle();
    expect(_inSheet(find.byType(ListTile)), findsOneWidget);
    expect(_inSheet(find.text('ミステリー')), findsOneWidget);
    expect(_inSheet(find.text('すべてのタグ（名前順）')), findsNothing);

    await tester.enterText(_inSheet(find.byType(TextField)), 'zzz');
    await tester.pumpAndSettle();
    expect(_inSheet(find.text('一致するタグはありません')), findsOneWidget);
  });

  testWidgets('シートで選ぶと絞り込んで閉じ、次に開くと最近使ったタグに出る', (WidgetTester tester) async {
    await _pump(tester, _manyTags);
    await _openSheet(tester);

    await _scrollSheetTo(tester, '歴史');
    await tester.tap(_inSheet(find.text('歴史')));
    await tester.pumpAndSettle();

    expect(find.byType(TagFilterSheet), findsNothing);
    expect(_container.read(selectedTagFilterProvider), 9);
    expect(_chip('歴史'), findsOneWidget);

    // もう一度開くと、最近使ったタグに出て、選んでいる印が付く
    await _openSheet(tester);
    expect(_inSheet(find.text('最近使ったタグ')), findsOneWidget);
    expect(_inSheet(find.text('歴史')), findsNWidgets(2));
    expect(_inSheet(find.byIcon(Icons.radio_button_checked)), findsNWidgets(2));
    expect(find.bySemanticsLabel('タグ「歴史」1冊、選択中'), findsNWidgets(2));
  });

  testWidgets('シートの「解除」でタグの絞り込みを外して閉じる', (WidgetTester tester) async {
    await _pump(tester, _manyTags);
    _container.read(selectedTagFilterProvider.notifier).state = 6;
    await tester.pumpAndSettle();
    await _openSheet(tester);

    await tester.tap(_inSheet(find.text('解除')));
    await tester.pumpAndSettle();

    expect(find.byType(TagFilterSheet), findsNothing);
    expect(_container.read(selectedTagFilterProvider), isNull);
  });

  testWidgets('キーボードが出ても、シートはその上に収まり「解除」が見える', (WidgetTester tester) async {
    await _pump(tester, _manyTags);
    // iPhone くらいの画面にして、キーボードを出す
    tester.view.physicalSize = const Size(390, 844);
    tester.view.viewInsets = const FakeViewPadding(bottom: 336);
    await tester.pumpAndSettle();
    await _openSheet(tester);

    expect(tester.takeException(), isNull);
    final clearButton = tester.getRect(_inSheet(find.text('解除')));
    expect(clearButton.bottom, lessThanOrEqualTo(844 - 336));
    expect(
      tester.getRect(_inSheet(find.byType(TextField))).top,
      greaterThan(0),
    );
  });
}
