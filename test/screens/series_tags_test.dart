import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/tag.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/repositories/tag_repository.dart';
import 'package:book_manager/screens/series_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class _FakeBooksNotifier extends BooksNotifier {
  _FakeBooksNotifier(this.books);
  final List<Book> books;

  @override
  Future<List<Book>> build() async => books;
}

/// タグと本の付き方をメモリ上に持つリポジトリ（DBに触れない）
class _FakeTagRepository extends TagRepository {
  _FakeTagRepository(List<String> names, this.links) {
    for (final name in names) {
      _add(name);
    }
  }

  final _tags = <Tag>[];
  final Map<String, Set<int>> links;
  var _nextId = 1;
  var failUpdate = false;

  Tag _add(String name) {
    final tag = Tag(id: _nextId++, name: name, createdAt: DateTime(2026));
    _tags.add(tag);
    return tag;
  }

  int idOf(String name) => _tags.firstWhere((t) => t.name == name).id;

  Set<String> namesOf(String bookId) => {
    for (final tag in _tags)
      if (links[bookId]?.contains(tag.id) ?? false) tag.name,
  };

  @override
  Future<List<TagWithBookCount>> getAllTags() async => [
    for (final tag in _tags)
      (
        tag: tag,
        bookCount: links.values.where((ids) => ids.contains(tag.id)).length,
      ),
  ];

  @override
  Future<Tag?> findTagByName(String name) async {
    for (final tag in _tags) {
      if (tag.name == Tag.normalizeName(name)) {
        return tag;
      }
    }
    return null;
  }

  @override
  Future<Tag> addTag(String name) async => _add(Tag.normalizeName(name));

  @override
  Future<Map<String, Set<int>>> getTagIdsByBook() async => {
    for (final MapEntry(:key, :value) in links.entries) key: {...value},
  };

  @override
  Future<void> updateTagsOfBooks({
    required Iterable<String> bookIds,
    Iterable<int> add = const [],
    Iterable<int> remove = const [],
  }) async {
    if (failUpdate) {
      throw Exception('db error');
    }
    for (final bookId in bookIds) {
      links[bookId] = {...?links[bookId], ...add}..removeAll(remove);
    }
  }
}

Book _volume(String id, double volume) => Book(
  id: id,
  title: 'ワンピース $volume',
  author: '',
  status: ReadingStatus.tsundoku,
  createdAt: DateTime(2026),
  seriesTitle: 'ワンピース',
  volumeNumber: volume,
);

void main() {
  late _FakeTagRepository repository;

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final books = [_volume('v1', 1), _volume('v2', 2), _volume('v3', 3)];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          booksProvider.overrideWith(() => _FakeBooksNotifier(books)),
          tagRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          home: SeriesScreen(seriesKey: books.first.seriesKey!),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder tile(String name) => find.widgetWithText(CheckboxListTile, name);

  bool? checkValue(WidgetTester tester, String name) =>
      tester.widget<CheckboxListTile>(tile(name)).value;

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byTooltip('タグを編集'));
    await tester.pumpAndSettle();
  }

  setUp(() {
    // 漫画: 全巻 / 完結済み: 1巻だけ / お気に入り: なし / 別の本: 漫画
    repository = _FakeTagRepository(
      ['漫画', '完結済み', 'お気に入り'],
      {
        'v1': {1, 2},
        'v2': {1},
        'v3': {1},
        'other': {1},
      },
    );
  });

  testWidgets('「タグを編集」で、全巻・一部（冊数付き）・なしを表示する', (tester) async {
    await pump(tester);
    await openSheet(tester);

    expect(find.text('シリーズ全巻のタグ'), findsOneWidget);
    expect(checkValue(tester, '漫画'), isTrue);
    expect(checkValue(tester, '完結済み'), isNull);
    expect(checkValue(tester, 'お気に入り'), isFalse);
    expect(find.text('1/3冊'), findsOneWidget);
  });

  testWidgets('一部のタグはタップで全巻に付け、もう一度で全巻から外す', (tester) async {
    await pump(tester);
    await openSheet(tester);

    await tester.tap(tile('完結済み'));
    await tester.pump();
    expect(checkValue(tester, '完結済み'), isTrue);
    expect(find.text('1/3冊'), findsNothing);

    await tester.tap(tile('完結済み'));
    await tester.pump();
    expect(checkValue(tester, '完結済み'), isFalse);
  });

  testWidgets('保存すると変えたタグだけを全巻に反映し、触らなかったタグとほかの本はそのまま', (tester) async {
    await pump(tester);
    await openSheet(tester);

    await tester.tap(tile('お気に入り'));
    await tester.tap(tile('漫画'));
    await tester.pump();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(repository.namesOf('v1'), {'完結済み', 'お気に入り'});
    expect(repository.namesOf('v2'), {'お気に入り'});
    expect(repository.namesOf('v3'), {'お気に入り'});
    expect(repository.namesOf('other'), {'漫画'});
    expect(find.text('3冊のタグを更新しました'), findsOneWidget);
  });

  testWidgets('何も変えずに保存したら、更新も知らせもしない', (tester) async {
    await pump(tester);
    await openSheet(tester);

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(repository.namesOf('v1'), {'漫画', '完結済み'});
    expect(find.text('3冊のタグを更新しました'), findsNothing);
  });

  testWidgets('新しいタグを作ると、全巻に付ける状態になる', (tester) async {
    await pump(tester);
    await openSheet(tester);

    await tester.tap(find.text('新しいタグ'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '少年漫画');
    await tester.tap(find.text('保存').last);
    await tester.pumpAndSettle();
    expect(checkValue(tester, '少年漫画'), isTrue);

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    for (final id in ['v1', 'v2', 'v3']) {
      expect(repository.namesOf(id), contains('少年漫画'));
    }
  });

  testWidgets('保存に失敗したら、その旨を表示する', (tester) async {
    repository.failUpdate = true;
    await pump(tester);
    await openSheet(tester);

    await tester.tap(tile('お気に入り'));
    await tester.pump();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('タグの更新に失敗しました。どの巻のタグも変わっていません'), findsOneWidget);
  });
}
