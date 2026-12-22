import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book_memo.dart';
import 'package:book_manager/models/image_draft.dart';
import 'package:book_manager/models/memo_image.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/widgets/memo_image_editor.dart';
import 'package:book_manager/widgets/readable_width.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('Memo');

/// メモの追加・編集画面
class MemoFormScreen extends HookConsumerWidget {
  const MemoFormScreen({
    super.key,
    required this.bookId,
    this.memo,
    this.initialType = MemoType.note,
  });

  final String bookId;
  final BookMemo? memo;

  /// 追加するときに最初に選んでおく種類（「引用を追加」から開いたときは引用）
  final MemoType initialType;

  bool get isEditing => memo != null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formKey = useMemoized(() => GlobalKey<FormState>());

    final contentController = useTextEditingController(
      text: memo?.content ?? '',
    );
    final pageController = useTextEditingController(
      text: memo?.page?.toString() ?? '',
    );
    final sectionController = useTextEditingController(
      text: memo?.section ?? '',
    );
    final commentController = useTextEditingController(
      text: memo?.comment ?? '',
    );

    final selectedType = useState(memo?.type ?? initialType);
    final usesSection = _usesSection(selectedType.value);
    final isCompleted = useState(memo?.isCompleted ?? false);
    final images = useState<List<ImageDraft>>([
      for (final image in memo?.images ?? const <MemoImage>[])
        ImageDraft.saved(image.fileName),
    ]);
    final isLoading = useState(false);

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? AppStrings.editMemo : AppStrings.addMemo),
        centerTitle: true,
      ),
      body: Form(
        key: formKey,
        child: ReadableWidth(
          builder: (context, margin) => ListView(
            padding: margin + const EdgeInsets.all(16),
            children: [
              // メモタイプ選択
              Text(
                AppStrings.memoTypeLabel,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: MemoType.values.map((type) {
                  final isSelected = selectedType.value == type;
                  return ChoiceChip(
                    label: Text('${type.icon} ${type.displayName}'),
                    selected: isSelected,
                    onSelected: (selected) {
                      if (selected) {
                        selectedType.value = type;
                      }
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              // ページ番号（任意）
              if (selectedType.value != MemoType.review)
                TextFormField(
                  controller: pageController,
                  decoration: const InputDecoration(
                    labelText: AppStrings.pageLabel,
                    hintText: AppStrings.pageHint,
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textInputAction: TextInputAction.next,
                ),
              if (selectedType.value != MemoType.review)
                const SizedBox(height: 16),

              // 章・セクション名（要約・引用の場合）
              if (usesSection)
                TextFormField(
                  controller: sectionController,
                  decoration: const InputDecoration(
                    labelText: AppStrings.sectionLabel,
                    hintText: AppStrings.sectionHint,
                    border: OutlineInputBorder(),
                  ),
                  textInputAction: TextInputAction.next,
                ),
              if (usesSection) const SizedBox(height: 16),

              // メモ本文（必須）
              TextFormField(
                controller: contentController,
                decoration: InputDecoration(
                  labelText: _contentLabel(selectedType.value),
                  hintText: _contentHint(selectedType.value),
                  border: const OutlineInputBorder(),
                ),
                maxLines: 5,
                textInputAction: TextInputAction.newline,
                validator: (value) {
                  // 写真を付けていれば、本文は空でもよい
                  if ((value == null || value.trim().isEmpty) &&
                      images.value.isEmpty) {
                    return AppStrings.contentOrImageRequired;
                  }
                  return null;
                },
              ),

              // 自分のコメント（引用の場合のみ。引用文と分けて書く）
              if (selectedType.value == MemoType.quote) ...[
                const SizedBox(height: 16),
                TextFormField(
                  controller: commentController,
                  decoration: const InputDecoration(
                    labelText: AppStrings.memoCommentLabel,
                    hintText: AppStrings.memoCommentHint,
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 3,
                  textInputAction: TextInputAction.newline,
                ),
              ],

              // 完了チェック（action タイプの場合のみ）
              if (selectedType.value == MemoType.action) ...[
                const SizedBox(height: 16),
                CheckboxListTile(
                  title: const Text(AppStrings.memoCompleted),
                  value: isCompleted.value,
                  onChanged: (value) {
                    isCompleted.value = value ?? false;
                  },
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                ),
              ],
              const SizedBox(height: 24),

              // 写真（撮る・選ぶ・外す・並べ替える）
              MemoImageEditor(
                images: images.value,
                onChanged: (value) => images.value = value,
              ),
              const SizedBox(height: 24),

              // 保存ボタン
              FilledButton.icon(
                onPressed: isLoading.value
                    ? null
                    : () => _saveMemo(
                        context,
                        ref,
                        formKey,
                        selectedType.value,
                        contentController.text,
                        pageController.text,
                        sectionController.text,
                        commentController.text,
                        isCompleted.value,
                        images.value,
                        isLoading,
                      ),
                icon: isLoading.value
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save),
                label: Text(isEditing ? AppStrings.update : AppStrings.save),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 章・セクション名を入れられる種類
  static bool _usesSection(MemoType type) =>
      type == MemoType.summary || type == MemoType.quote;

  String _contentLabel(MemoType type) {
    switch (type) {
      case MemoType.note:
        return AppStrings.memoContentLabelNote;
      case MemoType.quote:
        return AppStrings.memoContentLabelQuote;
      case MemoType.summary:
        return AppStrings.memoContentLabelSummary;
      case MemoType.review:
        return AppStrings.memoContentLabelReview;
      case MemoType.vocabulary:
        return AppStrings.memoContentLabelVocabulary;
      case MemoType.action:
        return AppStrings.memoContentLabelAction;
    }
  }

  String _contentHint(MemoType type) {
    switch (type) {
      case MemoType.note:
        return AppStrings.memoContentHintNote;
      case MemoType.quote:
        return AppStrings.memoContentHintQuote;
      case MemoType.summary:
        return AppStrings.memoContentHintSummary;
      case MemoType.review:
        return AppStrings.memoContentHintReview;
      case MemoType.vocabulary:
        return AppStrings.memoContentHintVocabulary;
      case MemoType.action:
        return AppStrings.memoContentHintAction;
    }
  }

  Future<void> _saveMemo(
    BuildContext context,
    WidgetRef ref,
    GlobalKey<FormState> formKey,
    MemoType type,
    String content,
    String page,
    String section,
    String comment,
    bool isCompleted,
    List<ImageDraft> images,
    ValueNotifier<bool> isLoading,
  ) async {
    if (!formKey.currentState!.validate()) {
      return;
    }

    isLoading.value = true;

    try {
      final repository = ref.read(bookMemoRepositoryProvider);
      // タイプに応じてページ番号・セクション名を制御
      final parsedPage = type != MemoType.review && page.trim().isNotEmpty
          ? int.tryParse(page.trim())
          : null;
      final trimmedSection = _usesSection(type) && section.trim().isNotEmpty
          ? section.trim()
          : null;
      final trimmedComment = type == MemoType.quote && comment.trim().isNotEmpty
          ? comment.trim()
          : null;

      // 撮った・選んだ画像を先にアプリのフォルダに写す（失敗したらメモも保存しない）
      final imageFileNames = [
        for (final image in images)
          image.fileName ?? await repository.saveImageFile(image.tempPath!),
      ];

      final int memoId;
      if (isEditing) {
        memoId = memo!.id;
        await repository.updateMemo(
          memo!.copyWith(
            type: type,
            content: content.trim(),
            page: parsedPage,
            section: trimmedSection,
            isCompleted: type == MemoType.action ? isCompleted : null,
            comment: trimmedComment,
          ),
        );
      } else {
        final added = await repository.addMemo(
          bookId: bookId,
          type: type,
          content: content.trim(),
          page: parsedPage,
          section: trimmedSection,
          isCompleted: type == MemoType.action ? isCompleted : null,
          comment: trimmedComment,
        );
        memoId = added.id;
      }
      // 画像を外したときは、使わなくなったファイルも消える
      if (isEditing || imageFileNames.isNotEmpty) {
        await repository.setImages(memoId, imageFileNames);
      }

      // 本の更新日時が変わるので、本棚の並びも取り直す
      ref
        ..invalidate(bookMemosProvider(bookId))
        ..invalidate(booksProvider);

      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isEditing ? AppStrings.memoUpdated : AppStrings.memoAdded,
            ),
          ),
        );
      }
    } catch (e, stackTrace) {
      _log.error(isEditing ? 'メモの更新に失敗' : 'メモの追加に失敗', e, stackTrace);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(AppStrings.memoSaveError),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      isLoading.value = false;
    }
  }
}
