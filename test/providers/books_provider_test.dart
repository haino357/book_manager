import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/books_provider.dart';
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
      overrides: [booksProvider.overrideWith(_FakeBooksNotifier.new)],
    );
    addTearDown(container.dispose);
  });

  Future<List<String>> filteredTitles() async {
    await container.read(booksProvider.future);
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
}
