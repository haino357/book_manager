import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 本棚をタグで絞り込むチップの一覧
///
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
          for (final (:tag, bookCount: _) in tags)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Semantics(
                label: AppStrings.tagFilterSemantics(tag.name),
                child: FilterChip(
                  label: Text(tag.name),
                  selected: selectedTagId == tag.id,
                  visualDensity: VisualDensity.compact,
                  selectedColor: colorScheme.tertiaryContainer,
                  checkmarkColor: colorScheme.onTertiaryContainer,
                  onSelected: (selected) {
                    ref.read(selectedTagFilterProvider.notifier).state =
                        selected ? tag.id : null;
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}
