import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

class _FakeBooksNotifier extends BooksNotifier {
  @override
  Future<List<Book>> build() async => [
    _book('お気に入りの積読', ReadingStatus.tsundoku, isFavorite: true),
    _book('積読', ReadingStatus.tsundoku),
    _book('お気に入りの読了', ReadingStatus.completed, isFavorite: true),
  ];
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

void main() {
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [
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
}
