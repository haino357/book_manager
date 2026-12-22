import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/recent_tag_provider.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/repositories/tag_repository.dart';
import 'package:book_manager/utils/tag_filter_order.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 本棚をタグで絞り込むボタン（検索欄の横に置く）
///
/// 押すと、タグを選ぶシートを開く。絞り込み中は塗りつぶしのアイコンに印を付ける。
/// タグが1つもないときは何も表示しない。
class TagFilterButton extends ConsumerWidget {
  const TagFilterButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tags = ref.watch(tagsProvider).valueOrNull ?? const [];
    if (tags.isEmpty) {
      return const SizedBox.shrink();
    }
    final selected = ref.watch(selectedTagProvider);
    return IconButton(
      tooltip: selected == null
          ? AppStrings.tagFilterSheetTitle
          : AppStrings.tagFilterActiveTooltip(selected.name),
      isSelected: selected != null,
      icon: const Icon(Icons.sell_outlined),
      selectedIcon: Badge(
        backgroundColor: Theme.of(context).colorScheme.primary,
        child: const Icon(Icons.sell),
      ),
      onPressed: () => unawaited(showTagFilterSheet(context)),
    );
  }
}

/// 本棚の絞り込みに使用中のタグのチップ
///
/// タップでシートを開いて別のタグに変えられ、✕ で絞り込みを解除する。
/// 絞り込んでいないときは何も表示せず、高さも取らない。
class TagFilter extends ConsumerWidget {
  const TagFilter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tag = ref.watch(selectedTagProvider);
    if (tag == null) {
      return const SizedBox.shrink();
    }
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: InputChip(
        avatar: Icon(
          Icons.sell_outlined,
          size: 18,
          color: colorScheme.onTertiaryContainer,
        ),
        // 長い名前は省略し、✕ が画面の外に出ないようにする
        label: Text(tag.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        labelStyle: TextStyle(color: colorScheme.onTertiaryContainer),
        backgroundColor: colorScheme.tertiaryContainer,
        deleteIconColor: colorScheme.onTertiaryContainer,
        visualDensity: VisualDensity.compact,
        tooltip: AppStrings.changeTagFilter,
        deleteButtonTooltipMessage: AppStrings.clearTagFilterTooltip,
        onPressed: () => unawaited(showTagFilterSheet(context)),
        onDeleted: () => unawaited(selectTagFilter(ref, null)),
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
