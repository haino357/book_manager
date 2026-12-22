import 'package:book_manager/models/tag.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/repositories/tag_repository.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// タグリポジトリのプロバイダー
final tagRepositoryProvider = Provider<TagRepository>((ref) {
  return TagRepository();
});

/// 本棚で絞り込むタグのID（null は絞り込まない）
final selectedTagFilterProvider = StateProvider<int?>((ref) => null);

/// 全てのタグ（名前順・本の冊数付き）を管理するNotifier
///
/// タグの追加・名前の変更・削除と、本へのタグの付け外しはここから行い、
/// 関係するプロバイダーを再取得させる。
class TagsNotifier extends AsyncNotifier<List<TagWithBookCount>> {
  @override
  Future<List<TagWithBookCount>> build() async {
    return await ref.read(tagRepositoryProvider).getAllTags();
  }

  /// タグを追加する（同じ名前があれば [DuplicateTagNameException]）
  Future<Tag> addTag(String name) async {
    final tag = await ref.read(tagRepositoryProvider).addTag(name);
    ref.invalidateSelf();
    return tag;
  }

  /// 名前でタグを探し、なければ追加する（本にタグを付けるときに使う）
  Future<Tag> findOrAddTag(String name) async {
    final repository = ref.read(tagRepositoryProvider);
    final existing = await repository.findTagByName(name);
    if (existing != null) {
      return existing;
    }
    return await addTag(name);
  }

  /// タグの名前を変える（同じ名前があれば [DuplicateTagNameException]）
  Future<void> renameTag(Tag tag, String name) async {
    await ref.read(tagRepositoryProvider).renameTag(tag, name);
    ref
      ..invalidateSelf()
      ..invalidate(bookTagsProvider);
  }

  /// タグを削除する（本からも外れる）
  Future<void> deleteTag(Tag tag) async {
    await ref.read(tagRepositoryProvider).deleteTag(tag.id);
    // 削除したタグで絞り込んでいたら解除する
    final filter = ref.read(selectedTagFilterProvider.notifier);
    if (filter.state == tag.id) {
      filter.state = null;
    }
    ref
      ..invalidateSelf()
      ..invalidate(bookTagsProvider)
      ..invalidate(tagIdsByBookProvider);
  }

  /// 本に付けるタグを [tagIds] に置き換える
  Future<void> setBookTags(String bookId, Iterable<int> tagIds) async {
    await ref.read(tagRepositoryProvider).setBookTags(bookId, tagIds);
    // 本の更新日時が変わるので、本棚の並びも取り直す
    ref
      ..invalidateSelf()
      ..invalidate(bookTagsProvider(bookId))
      ..invalidate(tagIdsByBookProvider)
      ..invalidate(booksProvider);
  }

  /// 複数の本（シリーズの全巻など）に、タグをまとめて付ける・外す
  Future<void> updateTagsOfBooks({
    required Iterable<String> bookIds,
    Iterable<int> add = const [],
    Iterable<int> remove = const [],
  }) async {
    await ref
        .read(tagRepositoryProvider)
        .updateTagsOfBooks(bookIds: bookIds, add: add, remove: remove);
    ref
      ..invalidateSelf()
      ..invalidate(bookTagsProvider)
      ..invalidate(tagIdsByBookProvider);
  }
}

/// 全てのタグのプロバイダー
final tagsProvider =
    AsyncNotifierProvider<TagsNotifier, List<TagWithBookCount>>(
      TagsNotifier.new,
    );

/// 本棚の絞り込みに使用中のタグ（絞り込んでいない・タグを読み込めていないときは null）
final selectedTagProvider = Provider<Tag?>((ref) {
  final selectedId = ref.watch(selectedTagFilterProvider);
  final tags = ref.watch(tagsProvider).valueOrNull ?? const [];
  for (final (:tag, bookCount: _) in tags) {
    if (tag.id == selectedId) {
      return tag;
    }
  }
  return null;
});

/// 特定の本に付いているタグ（名前順）
final bookTagsProvider = FutureProvider.family<List<Tag>, String>((
  ref,
  bookId,
) async {
  return await ref.read(tagRepositoryProvider).getTagsByBookId(bookId);
});

/// 本IDごとの、付いているタグIDの一覧（本棚の絞り込み用）
final tagIdsByBookProvider = FutureProvider<Map<String, Set<int>>>((ref) async {
  return await ref.read(tagRepositoryProvider).getTagIdsByBook();
});
