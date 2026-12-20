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
        home: Scaffold(body: Column(children: [TagFilter()])),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// チップの列に並んだタグの名前
List<String> _chipNames(WidgetTester tester) => [
  for (final chip in tester.widgetList<FilterChip>(find.byType(FilterChip)))
    (chip.label as Text).data!,
];

Finder _inSheet(Finder finder) =>
    find.descendant(of: find.byType(TagFilterSheet), matching: finder);

/// 列の最後の「すべてのタグ」のチップまでスクロールして、シートを開く
Future<void> _openSheet(WidgetTester tester) async {
  await tester.ensureVisible(find.text('すべてのタグ 10'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('すべてのタグ 10'));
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

  testWidgets('タグが少なければ全部並べ、「すべてのタグ」は出さない', (WidgetTester tester) async {
    await _pump(tester, _tags([('小説', 2), ('技術書', 5)]));

    expect(_chipNames(tester), ['技術書', '小説']);
    expect(find.textContaining('すべてのタグ'), findsNothing);
  });

  testWidgets('0冊のタグは列に出さず、そのときは「すべてのタグ」から選べる', (WidgetTester tester) async {
    await _pump(tester, _tags([('小説', 2), ('未分類', 0)]));

    expect(_chipNames(tester), ['小説']);
    expect(find.text('すべてのタグ 2'), findsOneWidget);
  });

  testWidgets('タグが多いときは本の多い8個と「すべてのタグ」を出す', (WidgetTester tester) async {
    await _pump(tester, _manyTags);

    expect(_chipNames(tester), [
      '技術書',
      '小説',
      'Flutter',
      '漫画',
      'AI',
      'ビジネス',
      'SF',
      'ミステリー',
    ]);
    expect(find.text('すべてのタグ 10'), findsOneWidget);
  });

  testWidgets('チップで選ぶと絞り込み、もう一度タップすると解除する', (WidgetTester tester) async {
    await _pump(tester, _manyTags);

    await tester.tap(find.widgetWithText(FilterChip, '小説'));
    await tester.pumpAndSettle();
    expect(_container.read(selectedTagFilterProvider), 7);
    expect(_preferences.getStringList('recent_filter_tag_ids'), ['7']);

    await tester.tap(find.widgetWithText(FilterChip, '小説'));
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

  testWidgets('シートで選ぶと絞り込んで閉じ、そのタグが列の先頭に出る', (WidgetTester tester) async {
    await _pump(tester, _manyTags);
    await _openSheet(tester);

    await _scrollSheetTo(tester, '歴史');
    await tester.tap(_inSheet(find.text('歴史')));
    await tester.pumpAndSettle();

    expect(find.byType(TagFilterSheet), findsNothing);
    expect(_container.read(selectedTagFilterProvider), 9);
    expect(_chipNames(tester).first, '歴史');
    expect(_chipNames(tester), hasLength(8));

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
