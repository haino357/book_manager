import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/tag.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/repositories/tag_repository.dart';
import 'package:book_manager/screens/book_form_screen.dart';
import 'package:book_manager/screens/home_screen.dart';
import 'package:book_manager/screens/tag_management_screen.dart';
import 'package:book_manager/widgets/book_card.dart';
import 'package:book_manager/widgets/book_tags_section.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// メモリ上でタグを管理するリポジトリ（DBに触れない）
class _FakeTagRepository extends TagRepository {
  _FakeTagRepository({List<String> tags = const []}) {
    for (final name in tags) {
      _add(name);
    }
  }

  final _tags = <Tag>[];
  final _links = <String, Set<int>>{};
  var _nextId = 1;

  Tag _add(String name) {
    final tag = Tag(id: _nextId++, name: name, createdAt: DateTime(2026));
    _tags.add(tag);
    return tag;
  }

  Tag tagNamed(String name) => _tags.firstWhere((t) => t.name == name);

  Set<String> tagNamesOf(String bookId) {
    final ids = _links[bookId] ?? const <int>{};
    return _tags.where((t) => ids.contains(t.id)).map((t) => t.name).toSet();
  }

  @override
  Future<List<TagWithBookCount>> getAllTags() async {
    final sorted = [..._tags]..sort((a, b) => a.name.compareTo(b.name));
    return [
      for (final tag in sorted)
        (
          tag: tag,
          bookCount: _links.values.where((ids) => ids.contains(tag.id)).length,
        ),
    ];
  }

  @override
  Future<Tag> addTag(String name) async {
    final existing = await findTagByName(name);
    if (existing != null) {
      throw DuplicateTagNameException(existing);
    }
    return _add(Tag.normalizeName(name));
  }

  @override
  Future<Tag?> findTagByName(String name) async {
    final lower = Tag.normalizeName(name).toLowerCase();
    for (final tag in _tags) {
      if (tag.name.toLowerCase() == lower) {
        return tag;
      }
    }
    return null;
  }

  @override
  Future<Tag> renameTag(Tag tag, String name) async {
    final renamed = tag.copyWith(name: Tag.normalizeName(name));
    _tags[_tags.indexWhere((t) => t.id == tag.id)] = renamed;
    return renamed;
  }

  @override
  Future<void> deleteTag(int id) async {
    _tags.removeWhere((t) => t.id == id);
    for (final ids in _links.values) {
      ids.remove(id);
    }
  }

  @override
  Future<List<Tag>> getTagsByBookId(String bookId) async {
    final ids = _links[bookId] ?? const <int>{};
    return _tags.where((t) => ids.contains(t.id)).toList();
  }

  @override
  Future<Map<String, Set<int>>> getTagIdsByBook() async {
    return {
      for (final entry in _links.entries)
        if (entry.value.isNotEmpty) entry.key: {...entry.value},
    };
  }

  @override
  Future<void> setBookTags(String bookId, Iterable<int> tagIds) async {
    _links[bookId] = tagIds.toSet();
  }
}

/// 決まった本を返し、追加した本を記録するNotifier（DBに触れない）
class _FakeBooksNotifier extends BooksNotifier {
  _FakeBooksNotifier([this._books = const []]);

  final List<Book> _books;

  @override
  Future<List<Book>> build() async => _books;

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
    return _book('new-book', title: title);
  }

  @override
  Future<void> updateBook(Book book) async {}
}

Book _book(String id, {String? title}) {
  return Book(
    id: id,
    title: title ?? id,
    author: '',
    status: ReadingStatus.tsundoku,
    createdAt: DateTime(2026),
  );
}

Future<void> _pump(
  WidgetTester tester,
  Widget home,
  _FakeTagRepository repository, {
  List<Book> books = const [],
}) async {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(_preferences),
        tagRepositoryProvider.overrideWithValue(repository),
        booksProvider.overrideWith(() => _FakeBooksNotifier(books)),
      ],
      child: MaterialApp(home: home),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _enterTagName(WidgetTester tester, String name) async {
  await tester.enterText(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    ),
    name,
  );
  await tester.tap(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(FilledButton, '保存'),
    ),
  );
  await tester.pumpAndSettle();
}

late SharedPreferences _preferences;

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    _preferences = await SharedPreferences.getInstance();
  });
  group('タグの管理画面', () {
    testWidgets('タグがないときは案内を表示し、追加するとタグが並ぶ', (WidgetTester tester) async {
      final repository = _FakeTagRepository();
      await _pump(tester, const TagManagementScreen(), repository);

      expect(find.text('タグはまだありません'), findsOneWidget);

      await tester.tap(find.text('タグを追加'));
      await tester.pumpAndSettle();
      await _enterTagName(tester, '  技術書 ');

      expect(find.text('技術書'), findsOneWidget);
      expect(find.text('0冊'), findsOneWidget);
      expect(find.text('タグはまだありません'), findsNothing);
    });

    testWidgets('空のタグ名・同じ名前のタグは保存できない', (WidgetTester tester) async {
      final repository = _FakeTagRepository(tags: ['Business']);
      await _pump(tester, const TagManagementScreen(), repository);

      await tester.tap(find.text('タグを追加'));
      await tester.pumpAndSettle();
      await _enterTagName(tester, '   ');
      expect(find.text('タグ名を入力してください'), findsOneWidget);

      await _enterTagName(tester, 'business');
      expect(find.text('同じ名前のタグがあります'), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(await repository.getAllTags(), hasLength(1));
    });

    testWidgets('タップで名前を変えられる', (WidgetTester tester) async {
      final repository = _FakeTagRepository(tags: ['小説']);
      await _pump(tester, const TagManagementScreen(), repository);

      await tester.tap(find.text('小説'));
      await tester.pumpAndSettle();
      expect(find.text('タグ名を変更'), findsOneWidget);
      await _enterTagName(tester, '文学');

      expect(find.text('文学'), findsOneWidget);
      expect(find.text('小説'), findsNothing);
    });

    testWidgets('確認してから削除し、付いていた冊数を伝える', (WidgetTester tester) async {
      final repository = _FakeTagRepository(tags: ['小説']);
      await repository.setBookTags('book-1', [repository.tagNamed('小説').id]);
      await _pump(tester, const TagManagementScreen(), repository);

      expect(find.text('1冊'), findsOneWidget);
      await tester.tap(find.byTooltip('タグを削除'));
      await tester.pumpAndSettle();
      expect(find.textContaining('1冊の本からこのタグが外れます'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, '削除'));
      await tester.pumpAndSettle();

      expect(find.text('「小説」を削除しました'), findsOneWidget);
      expect(find.text('タグはまだありません'), findsOneWidget);
      expect(repository.tagNamesOf('book-1'), isEmpty);
    });
  });

  group('本棚のタグの絞り込み', () {
    testWidgets('タグがないときはタグボタンもチップも表示しない', (WidgetTester tester) async {
      await _pump(
        tester,
        const HomeScreen(),
        _FakeTagRepository(),
        books: [_book('こころ')],
      );

      expect(find.byType(FilterChip), findsWidgets);
      expect(find.byTooltip('タグで絞り込む'), findsNothing);
      expect(find.byType(InputChip), findsNothing);
    });

    testWidgets('タグボタンのシートで選ぶとそのタグの本だけを表示し、✕ で解除する', (
      WidgetTester tester,
    ) async {
      final repository = _FakeTagRepository(tags: ['小説', '技術書']);
      await repository.setBookTags('こころ', [repository.tagNamed('小説').id]);
      await repository.setBookTags('Dart入門', [repository.tagNamed('技術書').id]);
      await _pump(
        tester,
        const HomeScreen(),
        repository,
        books: [_book('こころ'), _book('Dart入門'), _book('タグなし')],
      );
      expect(find.byType(BookCard), findsNWidgets(3));
      // 絞り込んでいないときは、タグを並べない
      expect(find.text('小説'), findsNothing);

      await tester.tap(find.byTooltip('タグで絞り込む'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('小説'));
      await tester.pumpAndSettle();
      expect(find.byType(BookCard), findsOneWidget);
      expect(find.text('こころ'), findsOneWidget);
      expect(find.widgetWithText(InputChip, '小説'), findsOneWidget);

      await tester.tap(find.byTooltip('タグの絞り込みを解除'));
      await tester.pumpAndSettle();
      expect(find.byType(BookCard), findsNWidgets(3));
      expect(find.byType(InputChip), findsNothing);
    });

    testWidgets('狭いスマホで文字を大きくしても、検索欄とボタンが崩れない', (WidgetTester tester) async {
      final repository = _FakeTagRepository(tags: ['小説']);
      await _pump(tester, const HomeScreen(), repository);
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'こころ');
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byTooltip('タグで絞り込む').hitTestable(), findsOneWidget);
      expect(find.byIcon(Icons.clear).hitTestable(), findsOneWidget);
    });
  });

  group('本の登録・編集画面のタグ', () {
    testWidgets('タグを選んで登録すると本にタグが付く', (WidgetTester tester) async {
      final repository = _FakeTagRepository(tags: ['小説', '技術書']);
      await _pump(tester, const BookFormScreen(), repository);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'タイトル *'),
        'こころ',
      );
      await tester.tap(find.widgetWithText(FilterChip, '小説'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '保存'));
      await tester.pumpAndSettle();

      expect(repository.tagNamesOf('new-book'), {'小説'});
    });

    testWidgets('「新しいタグ」でその場で作ったタグは選ばれた状態になる', (WidgetTester tester) async {
      final repository = _FakeTagRepository();
      await _pump(tester, const BookFormScreen(), repository);

      await tester.tap(find.text('新しいタグ'));
      await tester.pumpAndSettle();
      await _enterTagName(tester, 'ビジネス');

      final chip = tester.widget<FilterChip>(
        find.widgetWithText(FilterChip, 'ビジネス'),
      );
      expect(chip.selected, isTrue);
    });

    testWidgets('編集時は付いているタグが選ばれており、外して保存できる', (WidgetTester tester) async {
      final repository = _FakeTagRepository(tags: ['小説', '技術書']);
      await repository.setBookTags('x', [
        repository.tagNamed('小説').id,
        repository.tagNamed('技術書').id,
      ]);
      await _pump(tester, BookFormScreen(book: _book('x')), repository);

      FilterChip chip(String name) =>
          tester.widget<FilterChip>(find.widgetWithText(FilterChip, name));
      expect(chip('小説').selected, isTrue);
      expect(chip('技術書').selected, isTrue);

      await tester.tap(find.widgetWithText(FilterChip, '技術書'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '更新'));
      await tester.pumpAndSettle();

      expect(repository.tagNamesOf('x'), {'小説'});
    });

    testWidgets('編集時にタグを触らなければタグは保存し直さない', (WidgetTester tester) async {
      final repository = _FakeTagRepository(tags: ['小説']);
      await repository.setBookTags('x', [repository.tagNamed('小説').id]);
      await _pump(tester, BookFormScreen(book: _book('x')), repository);

      // 保存前にタグを外部で変えても、触っていなければ上書きしない
      await repository.setBookTags('x', []);
      await tester.tap(find.widgetWithText(FilledButton, '更新'));
      await tester.pumpAndSettle();

      expect(repository.tagNamesOf('x'), isEmpty);
    });
  });

  group('本の詳細画面のタグ', () {
    Widget section() => const Scaffold(body: BookTagsSection(bookId: 'x'));

    testWidgets('タグがなければその旨を表示する', (WidgetTester tester) async {
      await _pump(tester, section(), _FakeTagRepository(tags: ['小説']));

      expect(find.text('タグは付いていません'), findsOneWidget);
    });

    testWidgets('編集ボタンからタグを付けるとすぐに表示が変わる', (WidgetTester tester) async {
      final repository = _FakeTagRepository(tags: ['小説', '技術書']);
      await _pump(tester, section(), repository);

      await tester.tap(find.byTooltip('タグを編集'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, '技術書'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '保存'));
      await tester.pumpAndSettle();

      expect(repository.tagNamesOf('x'), {'技術書'});
      expect(find.text('タグは付いていません'), findsNothing);
      expect(find.text('技術書'), findsOneWidget);
      expect(find.text('タグを更新しました'), findsOneWidget);
    });
  });
}
