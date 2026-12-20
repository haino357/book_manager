import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/repositories/tag_repository.dart';
import 'package:book_manager/utils/tag_filter_order.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// 最近絞り込みに使ったタグの ID（新しい順・最大 [recentTagLimit] 個）
///
/// 端末ごとの表示の設定なので SharedPreferences に保存し、バックアップには含めない。
class RecentTagIdsNotifier extends Notifier<List<int>> {
  static const _key = 'recent_filter_tag_ids';

  @override
  List<int> build() {
    final saved = ref.read(sharedPreferencesProvider).getStringList(_key);
    return [
      for (final value in saved ?? const <String>[])
        if (int.tryParse(value) case final id?) id,
    ];
  }

  /// [tagId] を先頭に入れる（同じ ID は前のものを消し、削除したタグの ID は捨てる）
  Future<void> record(int tagId) async {
    final existing = ref
        .read(tagsProvider)
        .valueOrNull
        ?.map((entry) => entry.tag.id)
        .toSet();
    final ids = [
      tagId,
      ...state.where(
        (id) => id != tagId && (existing == null || existing.contains(id)),
      ),
    ].take(recentTagLimit).toList();
    state = ids;
    await ref.read(sharedPreferencesProvider).setStringList(_key, [
      for (final id in ids) '$id',
    ]);
  }
}

final recentTagIdsProvider = NotifierProvider<RecentTagIdsNotifier, List<int>>(
  RecentTagIdsNotifier.new,
);

/// 最近使ったタグ（新しい順。削除したタグは除く）
final recentTagsProvider = Provider<List<TagWithBookCount>>((ref) {
  final tags = ref.watch(tagsProvider).valueOrNull ?? const [];
  final byId = {for (final entry in tags) entry.tag.id: entry};
  return [
    for (final id in ref.watch(recentTagIdsProvider))
      if (byId[id] case final entry?) entry,
  ];
});

/// 本棚をタグ [tagId] で絞り込み、最近使ったタグに入れる（null なら解除する）
Future<void> selectTagFilter(WidgetRef ref, int? tagId) async {
  ref.read(selectedTagFilterProvider.notifier).state = tagId;
  if (tagId != null) {
    await ref.read(recentTagIdsProvider.notifier).record(tagId);
  }
}
