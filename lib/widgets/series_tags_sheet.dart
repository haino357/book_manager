import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/utils/series_tags.dart';
import 'package:book_manager/widgets/tag_selector.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// シリーズの全巻のタグをまとめて付け外しするシートを開く
///
/// 保存したら全巻に付ける・外すタグを、閉じたら null を返す。
Future<SeriesTagChanges?> showSeriesTagsSheet(
  BuildContext context, {
  required List<String> bookIds,
}) {
  return showModalBottomSheet<SeriesTagChanges>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _SeriesTagsSheet(bookIds: bookIds),
  );
}

class _SeriesTagsSheet extends HookConsumerWidget {
  const _SeriesTagsSheet({required this.bookIds});

  final List<String> bookIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tags = ref.watch(tagsProvider).valueOrNull;
    final tagIdsByBook = ref.watch(tagIdsByBookProvider).valueOrNull;
    // 触ったタグだけを入れる（タグID → 全巻に付けるなら true、外すなら false）
    final decisions = useState(<int, bool>{});
    final total = bookIds.toSet().length;
    final counts = tagIdsByBook == null
        ? null
        : countTagsOnBooks(bookIds, tagIdsByBook);
    final theme = Theme.of(context);

    void decide(int tagId, {required bool attach}) {
      decisions.value = {...decisions.value, tagId: attach};
    }

    Future<void> createTag() async {
      final name = await showTagNameDialog(
        context,
        title: AppStrings.newTag,
        existingTags: (tags ?? const []).map((entry) => entry.tag),
      );
      if (name == null) {
        return;
      }
      final tag = await ref.read(tagsProvider.notifier).findOrAddTag(name);
      // 作ったタグは全巻に付ける
      decide(tag.id, attach: true);
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(AppStrings.seriesTagsTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              AppStrings.seriesTagsGuide,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            if (tags == null || counts == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (tags.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  AppStrings.noTags,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final (:tag, bookCount: _) in tags)
                      _SeriesTagTile(
                        name: tag.name,
                        count: counts[tag.id] ?? 0,
                        total: total,
                        decision: decisions.value[tag.id],
                        onToggle: (attach) => decide(tag.id, attach: attach),
                      ),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.add),
                label: const Text(AppStrings.newTag),
                onPressed: tags == null ? null : createTag,
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: counts == null
                  ? null
                  : () => Navigator.of(context).pop(
                      seriesTagChanges(
                        counts: counts,
                        total: total,
                        decisions: decisions.value,
                      ),
                    ),
              child: const Text(AppStrings.save),
            ),
          ],
        ),
      ),
    );
  }
}

/// タグ1つ分の行（全巻・一部・なしをチェックボックスで表す）
class _SeriesTagTile extends StatelessWidget {
  const _SeriesTagTile({
    required this.name,
    required this.count,
    required this.total,
    required this.decision,
    required this.onToggle,
  });

  final String name;

  /// 今付いている冊数
  final int count;
  final int total;

  /// シートで決めたこと（触っていなければ null）
  final bool? decision;

  /// タップしたとき（全巻に付けるなら true、外すなら false）
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final coverage = switch (decision) {
      true => TagCoverage.all,
      false => TagCoverage.none,
      null => tagCoverage(count, total),
    };
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      tristate: true,
      value: switch (coverage) {
        TagCoverage.all => true,
        TagCoverage.some => null,
        TagCoverage.none => false,
      },
      title: Text(name),
      subtitle: coverage == TagCoverage.some
          ? Text(AppStrings.seriesTagPartial(count, total))
          : null,
      onChanged: (_) => onToggle(nextTagDecision(coverage)),
    );
  }
}
