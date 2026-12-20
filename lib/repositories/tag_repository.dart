import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/tag.dart';

/// タグと、そのタグが付いた本の冊数
typedef TagWithBookCount = ({Tag tag, int bookCount});

/// 同じ名前のタグがすでにあるときに投げる例外
class DuplicateTagNameException implements Exception {
  const DuplicateTagNameException(this.existing);

  /// すでにある同じ名前のタグ
  final Tag existing;

  @override
  String toString() => 'DuplicateTagNameException(${existing.name})';
}

/// タグのリポジトリ（データアクセス層）
class TagRepository {
  TagRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper();

  final DatabaseHelper _dbHelper;

  /// 全てのタグを名前順で取得（各タグが付いた本の冊数付き）
  Future<List<TagWithBookCount>> getAllTags() async {
    final maps = await _dbHelper.queryAllTagsWithBookCount();
    return maps
        .map(
          (map) =>
              (tag: Tag.fromMap(map), bookCount: map['book_count']! as int),
        )
        .toList();
  }

  /// タグを追加する
  ///
  /// 名前は [Tag.normalizeName] で整えてから保存する。
  /// 同じ名前（大文字・小文字は区別しない）のタグがあれば
  /// [DuplicateTagNameException] を投げる。
  Future<Tag> addTag(String name) async {
    final normalized = Tag.normalizeName(name);
    final existing = await findTagByName(normalized);
    if (existing != null) {
      throw DuplicateTagNameException(existing);
    }
    final createdAt = DateTime.now();
    final id = await _dbHelper.insertTag({
      'name': normalized,
      'created_at': createdAt.millisecondsSinceEpoch,
    });
    return Tag(id: id, name: normalized, createdAt: createdAt);
  }

  /// 名前でタグを探す（大文字・小文字は区別しない）
  Future<Tag?> findTagByName(String name) async {
    final map = await _dbHelper.queryTagByName(Tag.normalizeName(name));
    return map == null ? null : Tag.fromMap(map);
  }

  /// タグの名前を変える
  ///
  /// ほかのタグと同じ名前になる場合は [DuplicateTagNameException] を投げる。
  Future<Tag> renameTag(Tag tag, String name) async {
    final normalized = Tag.normalizeName(name);
    final existing = await findTagByName(normalized);
    if (existing != null && existing.id != tag.id) {
      throw DuplicateTagNameException(existing);
    }
    final renamed = tag.copyWith(name: normalized);
    await _dbHelper.updateTag(renamed.toMap());
    return renamed;
  }

  /// タグを削除する（本からも外れる）
  Future<void> deleteTag(int id) async {
    await _dbHelper.deleteTag(id);
  }

  /// 本に付いているタグを名前順で取得
  Future<List<Tag>> getTagsByBookId(String bookId) async {
    final maps = await _dbHelper.queryTagsByBookId(bookId);
    return maps.map(Tag.fromMap).toList();
  }

  /// 本IDごとの、付いているタグIDの一覧を取得（本棚の絞り込み用）
  Future<Map<String, Set<int>>> getTagIdsByBook() async {
    final rows = await _dbHelper.queryAllBookTags();
    final result = <String, Set<int>>{};
    for (final row in rows) {
      result
          .putIfAbsent(row['book_id']! as String, () => <int>{})
          .add(row['tag_id']! as int);
    }
    return result;
  }

  /// 本に付けるタグを [tagIds] に置き換え、本の更新日時を今にする
  Future<void> setBookTags(String bookId, Iterable<int> tagIds) async {
    await _dbHelper.replaceBookTags(bookId, tagIds);
    await _dbHelper.touchBook(bookId, DateTime.now());
  }

  /// 複数の本に、タグをまとめて付ける・外す（途中で失敗したら何も変えない）
  ///
  /// [add] は全ての本に付け、[remove] は全ての本から外す。ほかのタグはそのまま残す。
  /// シリーズ全体が本棚の上に来てしまわないよう、本の更新日時は変えない。
  Future<void> updateTagsOfBooks({
    required Iterable<String> bookIds,
    Iterable<int> add = const [],
    Iterable<int> remove = const [],
  }) async {
    await _dbHelper.updateTagsOfBooks(
      bookIds: bookIds,
      addTagIds: add,
      removeTagIds: remove,
    );
  }
}
