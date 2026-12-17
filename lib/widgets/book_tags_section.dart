import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/tag.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/widgets/tag_selector.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 本の詳細画面に表示するタグ
///
/// 付いているタグをチップで表示し、編集ボタンからタグを付け外しできる（すぐ保存される）。
class BookTagsSection extends ConsumerWidget {
  const BookTagsSection({super.key, required this.bookId});

  final String bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tags = ref.watch(bookTagsProvider(bookId)).valueOrNull ?? const [];
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        Icon(
          Icons.sell_outlined,
          size: 20,
          color: colorScheme.onSurfaceVariant,
          semanticLabel: AppStrings.tags,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: tags.isEmpty
              ? Text(
                  AppStrings.noTagsOnBook,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: colorScheme.outline),
                )
              : Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [for (final tag in tags) _TagLabel(tag: tag)],
                ),
        ),
        IconButton(
          icon: const Icon(Icons.edit_outlined),
          tooltip: AppStrings.editTags,
          onPressed: () => unawaited(_editTags(context, ref, tags)),
        ),
      ],
    );
  }

  Future<void> _editTags(
    BuildContext context,
    WidgetRef ref,
    List<Tag> current,
  ) async {
    final selected = await showModalBottomSheet<Set<int>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) =>
          _TagEditSheet(initial: current.map((tag) => tag.id).toSet()),
    );
    if (selected == null) {
      return;
    }
    await ref.read(tagsProvider.notifier).setBookTags(bookId, selected);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text(AppStrings.tagsUpdated)));
    }
  }
}

/// タグ1つ分の表示（タップできない小さなラベル）
class _TagLabel extends StatelessWidget {
  const _TagLabel({required this.tag});

  final Tag tag;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        tag.name,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: colorScheme.onTertiaryContainer),
      ),
    );
  }
}

/// タグを選び直すボトムシート（保存したら選んだタグIDを返す）
class _TagEditSheet extends HookWidget {
  const _TagEditSheet({required this.initial});

  final Set<int> initial;

  @override
  Widget build(BuildContext context) {
    final selected = useState(initial);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              AppStrings.editTags,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            Flexible(
              child: SingleChildScrollView(
                child: TagSelector(
                  selectedTagIds: selected.value,
                  onChanged: (value) => selected.value = value,
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(selected.value),
              child: const Text(AppStrings.save),
            ),
          ],
        ),
      ),
    );
  }
}
