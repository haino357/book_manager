import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/utils/date_formatter.dart';
import 'package:book_manager/widgets/book_search_dialog.dart';
import 'package:book_manager/widgets/star_rating.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 本の登録・編集画面
class BookFormScreen extends HookConsumerWidget {
  const BookFormScreen({super.key, this.book});
  final Book? book;

  bool get isEditing => book != null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formKey = useMemoized(() => GlobalKey<FormState>());

    final titleController = useTextEditingController(text: book?.title ?? '');
    final authorController = useTextEditingController(text: book?.author ?? '');
    final isbnController = useTextEditingController(text: book?.isbn ?? '');
    final coverUrlController = useTextEditingController(
      text: book?.coverUrl ?? '',
    );
    final priceController = useTextEditingController(
      text: book?.price?.toString() ?? '',
    );

    final selectedStatus = useState(book?.status ?? ReadingStatus.tsundoku);
    final isLoading = useState(false);
    final startedAt = useState<DateTime?>(book?.startedAt);
    final completedAt = useState<DateTime?>(book?.completedAt);
    final rating = useState<int?>(book?.rating);

    // coverUrlControllerの変更を監視してリビルドをトリガー
    useListenable(coverUrlController);

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? '本を編集' : '本を追加'),
        centerTitle: true,
        actions: [
          if (!isEditing)
            IconButton(
              icon: const Icon(Icons.search),
              tooltip: '書籍を検索',
              onPressed: () async {
                final result = await showBookSearchDialog(context);
                if (result != null) {
                  titleController.text = result.title;
                  authorController.text = result.authors;
                  if (result.isbn != null) {
                    isbnController.text = result.isbn!;
                  }
                  if (result.coverUrl != null) {
                    coverUrlController.text = result.coverUrl!;
                  }
                  if (result.price != null) {
                    priceController.text = result.price.toString();
                  }
                }
              },
            ),
        ],
      ),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // タイトル（必須）
            TextFormField(
              controller: titleController,
              decoration: const InputDecoration(
                labelText: 'タイトル *',
                hintText: '本のタイトルを入力',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'タイトルを入力してください';
                }
                return null;
              },
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 16),

            // 著者
            TextFormField(
              controller: authorController,
              decoration: const InputDecoration(
                labelText: '著者',
                hintText: '著者名を入力',
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 16),

            // ISBN
            TextFormField(
              controller: isbnController,
              decoration: const InputDecoration(
                labelText: 'ISBN',
                hintText: 'ISBN番号を入力',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 16),

            // 表紙画像URL
            TextFormField(
              controller: coverUrlController,
              decoration: const InputDecoration(
                labelText: '表紙画像URL',
                hintText: '画像のURLを入力',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 16),

            // 価格
            TextFormField(
              controller: priceController,
              decoration: const InputDecoration(
                labelText: '価格',
                hintText: '例: 1980',
                prefixText: '¥ ',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return null;
                }
                if (int.tryParse(value) == null) {
                  return '価格が大きすぎます';
                }
                return null;
              },
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: 24),

            // ステータス選択
            Text('読書ステータス', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            SegmentedButton<ReadingStatus>(
              segments: ReadingStatus.values
                  .map(
                    (status) => ButtonSegment<ReadingStatus>(
                      value: status,
                      label: Text(status.displayName),
                    ),
                  )
                  .toList(),
              selected: {selectedStatus.value},
              onSelectionChanged: (Set<ReadingStatus> newSelection) {
                final newStatus = newSelection.first;
                selectedStatus.value = newStatus;

                // ステータス変更時に日付をリセット
                if (newStatus.isNotStarted) {
                  startedAt.value = null;
                  completedAt.value = null;
                } else if (newStatus == ReadingStatus.reading) {
                  completedAt.value = null;
                  if (startedAt.value == null) {
                    startedAt.value = DateTime.now();
                  }
                } else if (newStatus == ReadingStatus.completed) {
                  if (startedAt.value == null) {
                    startedAt.value = DateTime.now();
                  }
                  if (completedAt.value == null) {
                    completedAt.value = DateTime.now();
                  }
                }
              },
            ),
            const SizedBox(height: 16),

            // 日付ピッカーフィールド
            if (selectedStatus.value == ReadingStatus.reading ||
                selectedStatus.value == ReadingStatus.completed)
              _DatePickerField(
                label: '読書開始日',
                date: startedAt.value,
                onDateChanged: (date) => startedAt.value = date,
              ),
            if (selectedStatus.value == ReadingStatus.completed)
              _DatePickerField(
                label: '読了日',
                date: completedAt.value,
                onDateChanged: (date) => completedAt.value = date,
              ),

            // 星評価（読了時のみ）
            if (selectedStatus.value == ReadingStatus.completed) ...[
              Text('評価', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              StarRating(
                rating: rating.value,
                onChanged: (value) => rating.value = value,
              ),
            ],

            const SizedBox(height: 16),

            // 表紙プレビュー
            if (coverUrlController.text.isNotEmpty) ...[
              Text('表紙プレビュー', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              _CoverPreview(url: coverUrlController.text),
              const SizedBox(height: 24),
            ],

            // 保存ボタン
            FilledButton.icon(
              onPressed: isLoading.value
                  ? null
                  : () => _saveBook(
                      context,
                      ref,
                      formKey,
                      titleController.text,
                      authorController.text,
                      isbnController.text,
                      coverUrlController.text,
                      priceController.text,
                      selectedStatus.value,
                      startedAt.value,
                      completedAt.value,
                      rating.value,
                      isLoading,
                    ),
              icon: isLoading.value
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save),
              label: Text(isEditing ? '更新' : '保存'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveBook(
    BuildContext context,
    WidgetRef ref,
    GlobalKey<FormState> formKey,
    String title,
    String author,
    String isbn,
    String coverUrl,
    String price,
    ReadingStatus status,
    DateTime? startedAt,
    DateTime? completedAt,
    int? rating,
    ValueNotifier<bool> isLoading,
  ) async {
    if (!formKey.currentState!.validate()) {
      return;
    }

    isLoading.value = true;

    try {
      final notifier = ref.read(booksProvider.notifier);

      if (isEditing) {
        await notifier.updateBook(
          book!.copyWith(
            title: title.trim(),
            author: author.trim(),
            isbn: isbn.trim().isEmpty ? null : isbn.trim(),
            coverUrl: coverUrl.trim().isEmpty ? null : coverUrl.trim(),
            price: int.tryParse(price),
            status: status,
            startedAt: startedAt,
            completedAt: completedAt,
            rating: rating,
          ),
        );
      } else {
        await notifier.addBook(
          title: title.trim(),
          author: author.trim(),
          isbn: isbn.trim().isEmpty ? null : isbn.trim(),
          coverUrl: coverUrl.trim().isEmpty ? null : coverUrl.trim(),
          price: int.tryParse(price),
          status: status,
          startedAt: startedAt,
          completedAt: completedAt,
          rating: rating,
        );
      }

      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(isEditing ? '本を更新しました' : '本を追加しました')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('エラーが発生しました: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      isLoading.value = false;
    }
  }
}

class _DatePickerField extends HookWidget {
  const _DatePickerField({
    required this.label,
    required this.date,
    required this.onDateChanged,
  });
  final String label;
  final DateTime? date;
  final ValueChanged<DateTime?> onDateChanged;

  @override
  Widget build(BuildContext context) {
    final displayText = date != null ? formatDate(date!) : '未設定';

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: date ?? DateTime.now(),
            firstDate: DateTime(2000),
            lastDate: DateTime.now(),
          );
          if (picked != null) {
            onDateChanged(picked);
          }
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            suffixIcon: const Icon(Icons.calendar_today),
          ),
          child: Text(displayText),
        ),
      ),
    );
  }
}

class _CoverPreview extends HookWidget {
  const _CoverPreview({required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    final hasError = useState(false);

    return Container(
      height: 200,
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(8),
      ),
      child: hasError.value
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.broken_image, color: Colors.grey[400], size: 48),
                  const SizedBox(height: 8),
                  Text('画像を読み込めません', style: TextStyle(color: Colors.grey[500])),
                ],
              ),
            )
          : ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                url,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    hasError.value = true;
                  });
                  return const SizedBox.shrink();
                },
              ),
            ),
    );
  }
}
