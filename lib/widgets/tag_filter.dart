import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/recent_tag_provider.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/repositories/tag_repository.dart';
import 'package:book_manager/utils/tag_filter_order.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 本棚をタグで絞り込むチップの列
///
/// よく使うタグ（選んでいるタグ・最近使ったタグ・本の多いタグ）を最大
/// [shelfTagLimit] 個並べ、出しきれないときは「すべてのタグ」のシートを開くチップを足す。
/// タグが1つもないときは何も表示しない。選べるタグは1つで、
/// 選んでいるタグをもう一度タップすると絞り込みを解除する。
class TagFilter extends ConsumerWidget {
  const TagFilter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tags = ref.watch(tagsProvider).valueOrNull ?? const [];
    final selectedTagId = ref.watch(selectedTagFilterProvider);
    if (tags.isEmpty) {
      return const SizedBox.shrink();
    }
    final shown = pickShelfTags(
      tags,
      selectedTagId: selectedTagId,
      recentTagIds: ref.watch(recentTagIdsProvider),
    );
    final colorScheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          Icon(
            Icons.sell_outlined,
            size: 20,
            color: colorScheme.onSurfaceVariant,
            semanticLabel: AppStrings.tags,
          ),
          const SizedBox(width: 8),
          for (final (:tag, :bookCount) in shown)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Semantics(
                label: AppStrings.tagFilterSemantics(tag.name, bookCount),
                excludeSemantics: true,
                selected: selectedTagId == tag.id,
                button: true,
                child: FilterChip(
                  label: Text(tag.name),
                  selected: selectedTagId == tag.id,
                  visualDensity: VisualDensity.compact,
                  selectedColor: colorScheme.tertiaryContainer,
                  checkmarkColor: colorScheme.onTertiaryContainer,
                  onSelected: (selected) {
                    unawaited(selectTagFilter(ref, selected ? tag.id : null));
                  },
                ),
              ),
            ),
          // 列に出しきれないタグがあるときだけ、全てのタグのシートを開くチップを出す
          if (shown.length < tags.length)
            Semantics(
              label: AppStrings.allTagsChipSemantics(tags.length),
              excludeSemantics: true,
              button: true,
              child: ActionChip(
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(AppStrings.allTagsChip(tags.length)),
                    const SizedBox(width: 2),
                    const Icon(Icons.arrow_drop_down, size: 18),
                  ],
                ),
                visualDensity: VisualDensity.compact,
                onPressed: () => unawaited(showTagFilterSheet(context)),
              ),
            ),
        ],
      ),
    );
  }
}

/// 全てのタグから検索して選ぶボトムシートを開く
Future<void> showTagFilterSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => const TagFilterSheet(),
  );
}

/// 「すべてのタグ」のボトムシート
///
/// 上に検索欄、その下に「最近使ったタグ」と「すべてのタグ（名前順）」を並べる。
/// 検索中は一致したタグだけを出す。タップでそのタグで絞り込んで閉じる。
class TagFilterSheet extends HookConsumerWidget {
  const TagFilterSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = useTextEditingController();
    final query = useValueListenable(controller).text;
    final tags = ref.watch(tagsProvider).valueOrNull ?? const [];
    final recent = ref.watch(recentTagsProvider).take(recentTagLimit).toList();
    final selectedTagId = ref.watch(selectedTagFilterProvider);
    final theme = Theme.of(context);
    final searching = query.trim().isNotEmpty;
    final matched = [
      for (final entry in tags)
        if (tagMatchesQuery(entry.tag.name, query)) entry,
    ];

    void select(int? tagId) {
      unawaited(selectTagFilter(ref, tagId));
      Navigator.of(context).pop();
    }

    // 見出しとタグの行を1つの一覧にまとめる（タグが多くても動くよう builder で作る）
    final items = <Object>[
      if (!searching && recent.isNotEmpty) ...[
        AppStrings.recentTags,
        ...recent,
      ],
      if (matched.isNotEmpty) ...[
        if (!searching) AppStrings.allTagsByName,
        ...matched,
      ],
    ];

    // 検索のキーボードが出たら、その上に収まるよう縮める
    final screenHeight = MediaQuery.sizeOf(context).height;
    final keyboardHeight = MediaQuery.viewInsetsOf(context).bottom;
    final height = (screenHeight * 0.75).clamp(
      0.0,
      screenHeight - keyboardHeight - 80,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: keyboardHeight),
      child: SizedBox(
        height: height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text(
                AppStrings.tagFilterSheetTitle,
                style: theme.textTheme.titleLarge,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: controller,
                decoration: InputDecoration(
                  hintText: AppStrings.searchTags,
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: items.isEmpty
                  ? Center(
                      child: Text(
                        AppStrings.noMatchingTags,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (context, index) => switch (items[index]) {
                        final String heading => _SheetHeading(heading),
                        final TagWithBookCount entry => _SheetTagTile(
                          entry: entry,
                          selected: entry.tag.id == selectedTagId,
                          onTap: () => select(entry.tag.id),
                        ),
                        _ => const SizedBox.shrink(),
                      },
                    ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: selectedTagId == null ? null : () => select(null),
                  child: const Text(AppStrings.clearTagFilter),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetHeading extends StatelessWidget {
  const _SheetHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
        child: Text(
          text,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

class _SheetTagTile extends StatelessWidget {
  const _SheetTagTile({
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  final TagWithBookCount entry;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    // 本が0冊のタグは目立たなくする
    final color = entry.bookCount == 0 ? colorScheme.onSurfaceVariant : null;
    return Semantics(
      label: AppStrings.tagSheetItemSemantics(
        entry.tag.name,
        entry.bookCount,
        selected: selected,
      ),
      excludeSemantics: true,
      button: true,
      selected: selected,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        leading: Icon(
          selected ? Icons.radio_button_checked : Icons.radio_button_off,
          color: selected ? colorScheme.primary : colorScheme.onSurfaceVariant,
        ),
        title: Text(entry.tag.name, style: TextStyle(color: color)),
        trailing: Text(
          AppStrings.tagBookCount(entry.bookCount),
          style: TextStyle(color: colorScheme.onSurfaceVariant),
        ),
        selected: selected,
        onTap: onTap,
      ),
    );
  }
}
