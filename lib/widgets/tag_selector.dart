import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/tag.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/repositories/tag_repository.dart';
import 'package:book_manager/widgets/text_edit_dialog.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// タグ名を入力するダイアログを開く
///
/// [existingTags] と同じ名前（大文字・小文字は区別しない）は入力できない。
/// 名前を変えるときは [editing] に変えるタグを渡す（そのタグ自身の名前は重複とみなさない）。
/// 保存したら整えたタグ名を、キャンセルしたら null を返す。
Future<String?> showTagNameDialog(
  BuildContext context, {
  required String title,
  required Iterable<Tag> existingTags,
  Tag? editing,
}) async {
  final otherNames = existingTags
      .where((tag) => tag.id != editing?.id)
      .map((tag) => tag.name.toLowerCase())
      .toSet();
  final name = await showTextEditDialog(
    context,
    title: title,
    label: AppStrings.tagName,
    hintText: AppStrings.tagNameHint,
    initialValue: editing?.name ?? '',
    validator: (value) {
      final normalized = Tag.normalizeName(value ?? '');
      if (normalized.isEmpty) {
        return AppStrings.tagNameRequired;
      }
      if (normalized.length > Tag.maxNameLength) {
        return AppStrings.tagNameTooLong(Tag.maxNameLength);
      }
      if (otherNames.contains(normalized.toLowerCase())) {
        return AppStrings.tagNameDuplicate;
      }
      return null;
    },
  );
  return name == null ? null : Tag.normalizeName(name);
}

/// 本に付けるタグを選ぶチップの一覧
///
/// 全てのタグをチップで並べ、タップで付け外しする。
/// 「新しいタグ」から、その場でタグを作って付けることもできる。
class TagSelector extends ConsumerWidget {
  const TagSelector({
    super.key,
    required this.selectedTagIds,
    required this.onChanged,
  });

  /// 選んでいるタグのID
  final Set<int> selectedTagIds;

  /// 選んだタグが変わったときに呼ばれる
  final ValueChanged<Set<int>> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tags = ref.watch(tagsProvider).valueOrNull ?? const [];

    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final (:tag, bookCount: _) in tags)
          FilterChip(
            label: Text(tag.name),
            selected: selectedTagIds.contains(tag.id),
            onSelected: (selected) {
              onChanged(
                selected
                    ? {...selectedTagIds, tag.id}
                    : ({...selectedTagIds}..remove(tag.id)),
              );
            },
          ),
        ActionChip(
          avatar: const Icon(Icons.add, size: 18),
          label: const Text(AppStrings.newTag),
          onPressed: () => _createTag(context, ref, tags),
        ),
      ],
    );
  }

  Future<void> _createTag(
    BuildContext context,
    WidgetRef ref,
    List<TagWithBookCount> tags,
  ) async {
    final name = await showTagNameDialog(
      context,
      title: AppStrings.newTag,
      existingTags: tags.map((entry) => entry.tag),
    );
    if (name == null) {
      return;
    }
    final tag = await ref.read(tagsProvider.notifier).findOrAddTag(name);
    onChanged({...selectedTagIds, tag.id});
  }
}
