import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/book_sort.dart';
import 'package:book_manager/providers/book_sort_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeBooksNotifier extends BooksNotifier {
  @override
  Future<List<Book>> build() async => [
    _book('お気に入りの積読', ReadingStatus.tsundoku, isFavorite: true),
    _book('積読', ReadingStatus.tsundoku),
    _book('お気に入りの読了', ReadingStatus.completed, isFavorite: true),
  ];
}

/// メモリ上で本を差し替え・削除できるNotifier（DBに触れない）
class _MutableBooksNotifier extends BooksNotifier {
  @override
  Future<List<Book>> build() async => [_book('積読', ReadingStatus.tsundoku)];

  void replace(Book book) {
    state = AsyncData([
      for (final b in state.requireValue) b.id == book.id ? book : b,
    ]);
  }

  void remove(String id) {
    state = AsyncData([
      for (final b in state.requireValue)
        if (b.id != id) b,
    ]);
  }
}

Book _book(String title, ReadingStatus status, {bool isFavorite = false}) {
  return Book(
    id: title,
    title: title,
    author: '',
    status: status,
    createdAt: DateTime(2026),
    isFavorite: isFavorite,
  );
}

late SharedPreferences _preferences;

void main() {
  // 並び順の保存がテストの間で残らないよう、毎回空にする
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    _preferences = await SharedPreferences.getInstance();
  });
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(_preferences),
        booksProvider.overrideWith(_FakeBooksNotifier.new),
        // タグ 1: お気に入りの積読・積読、タグ 2: お気に入りの読了
        tagIdsByBookProvider.overrideWith(
          (ref) async => {
            'お気に入りの積読': {1},
            '積読': {1},
            'お気に入りの読了': {2},
          },
        ),
      ],
    );
    addTearDown(container.dispose);
  });

  Future<List<String>> filteredTitles() async {
    await container.read(booksProvider.future);
    await container.read(tagIdsByBookProvider.future);
    return container
        .read(filteredBooksProvider)
        .requireValue
        .map((b) => b.title)
        .toList();
  }

  test('お気に入りのみに絞り込める', () async {
    container.read(favoriteOnlyFilterProvider.notifier).state = true;

    expect(await filteredTitles(), ['お気に入りの積読', 'お気に入りの読了']);
  });

  test('お気に入りとステータスを組み合わせて絞り込める', () async {
    container.read(favoriteOnlyFilterProvider.notifier).state = true;
    container.read(selectedStatusFilterProvider.notifier).state =
        ReadingStatus.tsundoku;

    expect(await filteredTitles(), ['お気に入りの積読']);
  });

  test('お気に入りの絞り込みが無効なら全て表示する', () async {
    expect(await filteredTitles(), hasLength(3));
  });

  test('タグで絞り込める', () async {
    container.read(selectedTagFilterProvider.notifier).state = 1;

    expect(await filteredTitles(), ['お気に入りの積読', '積読']);
  });

  test('タグとお気に入りを組み合わせて絞り込める', () async {
    container.read(selectedTagFilterProvider.notifier).state = 1;
    container.read(favoriteOnlyFilterProvider.notifier).state = true;

    expect(await filteredTitles(), ['お気に入りの積読']);
  });

  test('どの本にも付いていないタグで絞り込むと0冊になる', () async {
    container.read(selectedTagFilterProvider.notifier).state = 99;

    expect(await filteredTitles(), isEmpty);
  });

  group('bookByIdProvider', () {
    test('本を更新・削除すると、すぐに反映される', () async {
      final notifier = _MutableBooksNotifier();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(_preferences),
          booksProvider.overrideWith(() => notifier),
        ],
      );
      addTearDown(container.dispose);
      final values = <Book?>[];
      container.listen(
        bookByIdProvider('積読'),
        (previous, next) => values.add(next.valueOrNull),
        fireImmediately: true,
      );
      await container.read(booksProvider.future);

      expect(container.read(bookByIdProvider('積読')).valueOrNull?.title, '積読');

      notifier.replace(_book('積読', ReadingStatus.reading));
      expect(
        container.read(bookByIdProvider('積読')).valueOrNull?.status,
        ReadingStatus.reading,
      );

      notifier.remove('積読');
      expect(container.read(bookByIdProvider('積読')).valueOrNull, isNull);
      // 更新・削除のたびに通知されている
      expect(values.whereType<Book>().map((b) => b.status), [
        ReadingStatus.tsundoku,
        ReadingStatus.reading,
      ]);
      expect(values.last, isNull);
    });
  });

  group('並び替え', () {
    test('filteredBooksProvider は選んだ並び順で返す', () async {
      await container.read(booksProvider.future);
      final defaultOrder = container
          .read(filteredBooksProvider)
          .requireValue
          .map((b) => b.title)
          .toList();
      final byCreatedAt = [...container.read(booksProvider).requireValue]
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      expect(defaultOrder, byCreatedAt.map((b) => b.title).toList());

      await container
          .read(bookSortProvider.notifier)
          .setField(BookSortField.title);
      final byTitle = container
          .read(filteredBooksProvider)
          .requireValue
          .map((b) => b.title)
          .toList();
      expect(byTitle, [...byTitle]..sort());
    });

    test('基準を変えると向きは基準の最初の向きになり、選んだ並び順は保存する', () async {
      final notifier = container.read(bookSortProvider.notifier);

      await notifier.setField(BookSortField.title);
      expect(container.read(bookSortProvider).ascending, isTrue);
      await notifier.setAscending(false);
      expect(
        container.read(bookSortProvider),
        const BookSort(field: BookSortField.title, ascending: false),
      );
      await notifier.setField(BookSortField.rating);
      expect(container.read(bookSortProvider).ascending, isFalse);

      // 次に開いたとき（新しい ProviderContainer）も同じ並び順
      final reopened = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(_preferences)],
      );
      addTearDown(reopened.dispose);
      expect(
        reopened.read(bookSortProvider),
        const BookSort(field: BookSortField.rating, ascending: false),
      );
    });

    test('保存した値が分からなければ、最初の並び順にする', () async {
      SharedPreferences.setMockInitialValues({'book_sort_field': 'unknown'});
      final preferences = await SharedPreferences.getInstance();
      final fresh = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      );
      addTearDown(fresh.dispose);
      expect(fresh.read(bookSortProvider), BookSort.defaultSort);
    });
  });
}
