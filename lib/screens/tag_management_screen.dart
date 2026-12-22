import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/tag.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/repositories/tag_repository.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/widgets/readable_width.dart';
import 'package:book_manager/widgets/tag_selector.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('Tags');

/// タグの管理画面（作成・名前の変更・削除）
class TagManagementScreen extends ConsumerWidget {
  const TagManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tagsAsync = ref.watch(tagsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.tagManagement),
        centerTitle: true,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            unawaited(_addTag(context, ref, tagsAsync.valueOrNull ?? const [])),
        icon: const Icon(Icons.add),
        label: const Text(AppStrings.addTag),
      ),
      body: tagsAsync.when(
        data: (tags) {
          if (tags.isEmpty) {
            return _buildEmptyState(context);
          }
          return ReadableWidth(
            builder: (context, margin) => ListView.separated(
              // FAB と最後のタグが重ならないよう下に余白を取る
              padding: margin + const EdgeInsets.only(bottom: 88),
              itemCount: tags.length + 1,
              separatorBuilder: (context, index) => index == 0
                  ? const SizedBox.shrink()
                  : const Divider(height: 1),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Text(
                      AppStrings.tagManagementDescription,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  );
                }
                final (:tag, :bookCount) = tags[index - 1];
                return ListTile(
                  leading: const Icon(Icons.sell_outlined),
                  title: Text(tag.name),
                  subtitle: Text(AppStrings.tagBookCount(bookCount)),
                  onTap: () => unawaited(_renameTag(context, ref, tags, tag)),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: AppStrings.deleteTag,
                    onPressed: () =>
                        unawaited(_deleteTag(context, ref, tag, bookCount)),
                  ),
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) =>
            Center(child: Text(AppStrings.errorOccurredWithDetail(error))),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.sell_outlined,
            size: 80,
            color: colorScheme.outlineVariant,
          ),
          const SizedBox(height: 16),
          Text(
            AppStrings.noTags,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Text(
            AppStrings.noTagsGuide,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: colorScheme.outline),
          ),
        ],
      ),
    );
  }

  Future<void> _addTag(
    BuildContext context,
    WidgetRef ref,
    List<TagWithBookCount> tags,
  ) async {
    final name = await showTagNameDialog(
      context,
      title: AppStrings.addTag,
      existingTags: tags.map((entry) => entry.tag),
    );
    if (name == null || !context.mounted) {
      return;
    }
    await _run(context, () => ref.read(tagsProvider.notifier).addTag(name));
  }

  Future<void> _renameTag(
    BuildContext context,
    WidgetRef ref,
    List<TagWithBookCount> tags,
    Tag tag,
  ) async {
    final name = await showTagNameDialog(
      context,
      title: AppStrings.renameTag,
      existingTags: tags.map((entry) => entry.tag),
      editing: tag,
    );
    if (name == null || name == tag.name || !context.mounted) {
      return;
    }
    await _run(
      context,
      () => ref.read(tagsProvider.notifier).renameTag(tag, name),
    );
  }

  Future<void> _deleteTag(
    BuildContext context,
    WidgetRef ref,
    Tag tag,
    int bookCount,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(AppStrings.deleteTag),
        content: Text(AppStrings.deleteTagConfirm(tag.name, bookCount)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text(AppStrings.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    final deleted = await _run(
      context,
      () => ref.read(tagsProvider.notifier).deleteTag(tag),
    );
    if (deleted && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppStrings.tagDeleted(tag.name))));
    }
  }

  /// 処理を実行し、失敗したらエラーを表示する（成功したら true）
  Future<bool> _run(
    BuildContext context,
    Future<Object?> Function() action,
  ) async {
    try {
      await action();
      return true;
    } on DuplicateTagNameException {
      if (context.mounted) {
        _showError(context, AppStrings.tagNameDuplicate);
      }
    } catch (e, stackTrace) {
      _log.error('タグの操作に失敗', e, stackTrace);
      if (context.mounted) {
        _showError(context, AppStrings.errorOccurredWithDetail(e));
      }
    }
    return false;
  }

  void _showError(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }
}
