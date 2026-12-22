import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/book_search_result.dart';
import 'package:book_manager/models/image_draft.dart';
import 'package:book_manager/models/purchase_info.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/purchase_info_provider.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/screens/barcode_scanner_screen.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/utils/series_guess.dart';
import 'package:book_manager/widgets/book_search_dialog.dart';
import 'package:book_manager/widgets/cover_photo_field.dart';
import 'package:book_manager/widgets/date_picker_field.dart';
import 'package:book_manager/widgets/purchase_info_fields.dart';
import 'package:book_manager/widgets/purchase_info_section.dart';
import 'package:book_manager/widgets/readable_width.dart';
import 'package:book_manager/widgets/reading_progress.dart';
import 'package:book_manager/widgets/reading_status_selector.dart';
import 'package:book_manager/widgets/star_rating.dart';
import 'package:book_manager/widgets/tag_selector.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('BookForm');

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
    final publisherController = useTextEditingController(
      text: book?.publisher ?? '',
    );
    final isbnController = useTextEditingController(text: book?.isbn ?? '');
    final coverUrlController = useTextEditingController(
      text: book?.coverUrl ?? '',
    );
    final priceController = useTextEditingController(
      text: book?.price?.toString() ?? '',
    );
    final totalPagesController = useTextEditingController(
      text: book?.totalPages?.toString() ?? '',
    );
    final currentPageController = useTextEditingController(
      text: book?.currentPage?.toString() ?? '',
    );
    final seriesTitleController = useTextEditingController(
      text: book?.seriesTitle ?? '',
    );
    final volumeController = useTextEditingController(
      text: book?.volumeNumber != null
          ? formatVolumeNumber(book!.volumeNumber!)
          : '',
    );

    final selectedStatus = useState(book?.status ?? ReadingStatus.tsundoku);
    final isLoading = useState(false);
    // 撮った・選んだ表紙の写真（表紙の URL より優先して表示する）
    final coverPhoto = useState<ImageDraft?>(
      book?.coverImage == null ? null : ImageDraft.saved(book!.coverImage!),
    );
    final startedAt = useState<DateTime?>(book?.startedAt);
    final completedAt = useState<DateTime?>(book?.completedAt);
    final rating = useState<int?>(book?.rating);
    // 登録時に購入情報も一緒に記録するか（編集時は詳細画面から管理する）
    final recordPurchase = useState(false);
    final purchaseDraft = useState(const PurchaseInfoDraft());
    // 選んだタグ。null はまだ変えていない（編集時は今付いているタグを表示する）
    final editedTagIds = useState<Set<int>?>(null);
    final currentTags = isEditing
        ? ref.watch(bookTagsProvider(book!.id)).valueOrNull
        : null;
    final selectedTagIds =
        editedTagIds.value ??
        currentTags?.map((tag) => tag.id).toSet() ??
        const <int>{};

    // coverUrlControllerの変更を監視してリビルドをトリガー
    useListenable(coverUrlController);

    /// 書籍検索で選んだ本の情報を入力欄に入れる
    void applySearchResult(BookSearchResult result) {
      titleController.text = result.title;
      authorController.text = result.authors;
      if (result.publisher != null) {
        publisherController.text = result.publisher!;
      }
      if (result.isbn != null) {
        isbnController.text = result.isbn!;
      }
      if (result.coverUrl != null) {
        coverUrlController.text = result.coverUrl!;
      }
      if (result.price != null) {
        priceController.text = result.price.toString();
      }
      if (result.pageCount != null) {
        totalPagesController.text = result.pageCount.toString();
      }
      // タイトルからシリーズ名・巻数を推測して入れておく（外れたら直せる）
      final guess = guessSeries(result.title);
      seriesTitleController.text = guess?.seriesTitle ?? '';
      final volume = guess?.volumeNumber ?? result.seriesVolume;
      volumeController.text = volume != null ? formatVolumeNumber(volume) : '';
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? AppStrings.editBook : AppStrings.addBook),
        centerTitle: true,
        actions: [
          if (!isEditing)
            IconButton(
              icon: const Icon(Icons.qr_code_scanner),
              tooltip: AppStrings.scanBarcode,
              onPressed: () async {
                final isbn = await ref.read(barcodeScannerLauncherProvider)(
                  context,
                );
                if (isbn == null || !context.mounted) {
                  return;
                }
                // 検索で見つからなくても ISBN は残るよう、先に入れておく
                isbnController.text = isbn;
                final result = await showBookSearchDialog(
                  context,
                  initialQuery: isbn,
                );
                if (result != null) {
                  applySearchResult(result);
                }
              },
            ),
          if (!isEditing)
            IconButton(
              icon: const Icon(Icons.search),
              tooltip: AppStrings.searchBooks,
              onPressed: () async {
                final result = await showBookSearchDialog(context);
                if (result != null) {
                  applySearchResult(result);
                }
              },
            ),
        ],
      ),
      body: Form(
        key: formKey,
        child: ReadableWidth(
          builder: (context, margin) => ListView(
            padding: margin + const EdgeInsets.all(16),
            children: [
              // タイトル（必須）
              TextFormField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: AppStrings.titleLabel,
                  hintText: AppStrings.titleHint,
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return AppStrings.titleRequired;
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
                  labelText: AppStrings.authorLabel,
                  hintText: AppStrings.authorHint,
                  border: OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),

              // 出版社
              TextFormField(
                controller: publisherController,
                decoration: const InputDecoration(
                  labelText: AppStrings.publisherLabel,
                  hintText: AppStrings.publisherHint,
                  border: OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),

              // シリーズ名・巻数
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: seriesTitleController,
                      decoration: const InputDecoration(
                        labelText: AppStrings.seriesTitleLabel,
                        hintText: AppStrings.seriesTitleHint,
                        hintMaxLines: 2,
                        border: OutlineInputBorder(),
                      ),
                      textInputAction: TextInputAction.next,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: volumeController,
                      decoration: const InputDecoration(
                        labelText: AppStrings.volumeNumberLabel,
                        hintText: AppStrings.volumeNumberHint,
                        suffixText: AppStrings.volumeSuffix,
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: _validateVolume,
                      textInputAction: TextInputAction.next,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // ISBN
              TextFormField(
                controller: isbnController,
                decoration: const InputDecoration(
                  labelText: AppStrings.isbn,
                  hintText: AppStrings.isbnHint,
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
                  labelText: AppStrings.coverUrlLabel,
                  hintText: AppStrings.coverUrlHint,
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),

              // 表紙の写真
              CoverPhotoField(
                photo: coverPhoto.value,
                onChanged: (value) => coverPhoto.value = value,
              ),
              const SizedBox(height: 16),

              // 価格
              TextFormField(
                controller: priceController,
                decoration: const InputDecoration(
                  labelText: AppStrings.price,
                  hintText: AppStrings.priceHint,
                  prefixText: AppStrings.pricePrefix,
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return null;
                  }
                  if (int.tryParse(value) == null) {
                    return AppStrings.priceTooLarge;
                  }
                  return null;
                },
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),

              // 総ページ数
              TextFormField(
                controller: totalPagesController,
                decoration: const InputDecoration(
                  labelText: AppStrings.totalPages,
                  hintText: AppStrings.totalPagesHint,
                  suffixText: AppStrings.pageSuffix,
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                inputFormatters: pageInputFormatters,
                validator: validatePageInput,
                textInputAction: TextInputAction.done,
              ),
              const SizedBox(height: 24),

              // タグ
              Text(
                AppStrings.tags,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              TagSelector(
                selectedTagIds: selectedTagIds,
                onChanged: (value) => editedTagIds.value = value,
              ),
              const SizedBox(height: 24),

              // ステータス選択
              Text(
                AppStrings.readingStatus,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              ReadingStatusSelector(
                selected: selectedStatus.value,
                onChanged: (newStatus) {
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
                DatePickerField(
                  label: AppStrings.startedDate,
                  date: startedAt.value,
                  onDateChanged: (date) => startedAt.value = date,
                ),
              if (selectedStatus.value == ReadingStatus.completed)
                DatePickerField(
                  label: AppStrings.completedDate,
                  date: completedAt.value,
                  onDateChanged: (date) => completedAt.value = date,
                ),

              // 読んだページ（読書中のみ。読了なら総ページ数まで読んだことにする）
              if (selectedStatus.value == ReadingStatus.reading) ...[
                TextFormField(
                  controller: currentPageController,
                  decoration: const InputDecoration(
                    labelText: AppStrings.currentPage,
                    hintText: AppStrings.currentPageHint,
                    suffixText: AppStrings.pageSuffix,
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: pageInputFormatters,
                  validator: (value) => validatePageInput(
                    value,
                    allowZero: true,
                    max: parsePageInput(totalPagesController.text),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // 星評価（読了時のみ）
              if (selectedStatus.value == ReadingStatus.completed) ...[
                Text(
                  AppStrings.rating,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                StarRating(
                  rating: rating.value,
                  onChanged: (value) => rating.value = value,
                ),
              ],

              const SizedBox(height: 16),

              // 購入情報（編集時）。1冊に複数あるため、詳細画面と同じ一覧から
              // 追加・修正・削除する（この画面の保存ボタンとは別にすぐ保存される）
              if (isEditing) ...[
                PurchaseInfoSection(bookId: book!.id),
                const SizedBox(height: 24),
              ],

              // 購入情報（登録時のみ。未購入の本には付けない）
              if (!isEditing &&
                  selectedStatus.value != ReadingStatus.wishlist) ...[
                SwitchListTile(
                  title: const Text(AppStrings.recordPurchaseInfoOnAdd),
                  value: recordPurchase.value,
                  contentPadding: EdgeInsets.zero,
                  onChanged: (value) {
                    if (value) {
                      // 支払額は本の価格、購入日は今日を初期値にする
                      final now = DateTime.now();
                      purchaseDraft.value = purchaseDraft.value.copyWith(
                        price:
                            purchaseDraft.value.price ??
                            int.tryParse(priceController.text),
                        purchasedAt:
                            purchaseDraft.value.purchasedAt ??
                            DateTime(now.year, now.month, now.day),
                      );
                    }
                    recordPurchase.value = value;
                  },
                ),
                if (recordPurchase.value) ...[
                  const SizedBox(height: 8),
                  PurchaseInfoFields(
                    value: purchaseDraft.value,
                    onChanged: (value) => purchaseDraft.value = value,
                  ),
                ],
                const SizedBox(height: 24),
              ],

              // 表紙プレビュー（表紙の写真があれば、写真の見本を上の欄に出す）
              if (coverPhoto.value == null &&
                  coverUrlController.text.isNotEmpty) ...[
                Text(
                  AppStrings.coverPreview,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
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
                        publisherController.text,
                        isbnController.text,
                        coverUrlController.text,
                        coverPhoto.value,
                        priceController.text,
                        totalPagesController.text,
                        currentPageController.text,
                        seriesTitleController.text,
                        volumeController.text,
                        selectedStatus.value,
                        startedAt.value,
                        completedAt.value,
                        rating.value,
                        recordPurchase.value &&
                                selectedStatus.value != ReadingStatus.wishlist
                            ? purchaseDraft.value
                            : null,
                        editedTagIds.value,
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

  Future<void> _saveBook(
    BuildContext context,
    WidgetRef ref,
    GlobalKey<FormState> formKey,
    String title,
    String author,
    String publisher,
    String isbn,
    String coverUrl,
    ImageDraft? coverPhoto,
    String price,
    String totalPages,
    String currentPage,
    String seriesTitle,
    String volume,
    ReadingStatus status,
    DateTime? startedAt,
    DateTime? completedAt,
    int? rating,
    PurchaseInfoDraft? purchase,
    Set<int>? tagIds,
    ValueNotifier<bool> isLoading,
  ) async {
    if (!formKey.currentState!.validate()) {
      return;
    }

    isLoading.value = true;

    try {
      final notifier = ref.read(booksProvider.notifier);
      final String bookId;
      final total = parsePageInput(totalPages);
      // 読んだページは読書中のときだけ入力欄から取る（読了・未読はリポジトリで合わせる）
      final current = status == ReadingStatus.reading
          ? parsePageInput(currentPage, allowZero: true)
          : book?.currentPage;
      final trimmedSeries = seriesTitle.trim();
      final series = trimmedSeries.isEmpty ? null : trimmedSeries;
      final volumeNumber = parseVolumeInput(volume);
      // 撮った・選んだばかりの表紙の写真は、アプリのフォルダに写してから本に付ける
      final coverImage = switch (coverPhoto) {
        null => null,
        ImageDraft(:final tempPath?) =>
          await ref.read(bookRepositoryProvider).saveCoverImageFile(tempPath),
        ImageDraft(:final fileName) => fileName,
      };

      if (isEditing) {
        bookId = book!.id;
        await notifier.updateBook(
          book!.copyWith(
            title: title.trim(),
            author: author.trim(),
            publisher: publisher.trim().isEmpty ? null : publisher.trim(),
            isbn: isbn.trim().isEmpty ? null : isbn.trim(),
            coverUrl: coverUrl.trim().isEmpty ? null : coverUrl.trim(),
            coverImage: coverImage,
            price: int.tryParse(price),
            totalPages: total,
            currentPage: current,
            seriesTitle: series,
            volumeNumber: volumeNumber,
            status: status,
            startedAt: startedAt,
            completedAt: completedAt,
            rating: rating,
          ),
        );
      } else {
        final added = await notifier.addBook(
          title: title.trim(),
          author: author.trim(),
          publisher: publisher.trim().isEmpty ? null : publisher.trim(),
          isbn: isbn.trim().isEmpty ? null : isbn.trim(),
          coverUrl: coverUrl.trim().isEmpty ? null : coverUrl.trim(),
          coverImage: coverImage,
          price: int.tryParse(price),
          totalPages: total,
          currentPage: current,
          seriesTitle: series,
          volumeNumber: volumeNumber,
          status: status,
          startedAt: startedAt,
          completedAt: completedAt,
          rating: rating,
        );
        bookId = added.id;
        if (purchase != null) {
          await ref
              .read(purchaseInfoRepositoryProvider)
              .addPurchaseInfo(bookId: added.id, draft: purchase);
          // 積読の金額などに購入情報を使うので、本の一覧から取り直す
          ref.invalidate(booksProvider);
        }
      }

      // タグを変えたときだけ保存する（tagIds が null なら変えていない）
      if (tagIds != null) {
        await ref.read(tagsProvider.notifier).setBookTags(bookId, tagIds);
      }

      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isEditing ? AppStrings.bookUpdated : AppStrings.bookAdded,
            ),
          ),
        );
      }
    } catch (e, stackTrace) {
      _log.error(isEditing ? '本の更新に失敗' : '本の登録に失敗', e, stackTrace);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppStrings.errorOccurredWithDetail(e)),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      isLoading.value = false;
    }
  }

  /// 巻数の入力欄の確認（空はよい。0以上の数でなければエラー）
  static String? _validateVolume(String? value) {
    try {
      parseVolumeInput(value ?? '');
      return null;
    } on FormatException {
      return AppStrings.volumeNumberInvalid;
    }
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
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: hasError.value
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.broken_image,
                    color: Theme.of(context).colorScheme.outlineVariant,
                    size: 48,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppStrings.coverLoadError,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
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
