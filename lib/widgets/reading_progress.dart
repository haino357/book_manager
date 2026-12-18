import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// ページ数の入力欄で受け付ける最大値（誤入力で極端な値が入らないようにする）
const maxPageNumber = 100000;

/// ページ数の入力欄の入力制限（数字だけ）
final pageInputFormatters = <TextInputFormatter>[
  FilteringTextInputFormatter.digitsOnly,
];

/// ページ数の入力を検証する（空欄は「未入力」として受け付ける）
///
/// [allowZero] が true なら 0 も受け付ける（読んだページ用）。
/// [max] を渡すと、それより大きい数を受け付けない（総ページ数を超える読んだページなど）。
String? validatePageInput(String? value, {bool allowZero = false, int? max}) {
  if (value == null || value.isEmpty) {
    return null;
  }
  final number = int.tryParse(value);
  if (number == null || number > maxPageNumber) {
    return AppStrings.pageNumberTooLarge;
  }
  if (number < (allowZero ? 0 : 1)) {
    return AppStrings.pageNumberInvalid;
  }
  if (max != null && number > max) {
    return AppStrings.currentPageExceedsTotal(max);
  }
  return null;
}

/// 入力されたページ数を数にする（空欄・0 以下は null）
int? parsePageInput(String value, {bool allowZero = false}) {
  final number = int.tryParse(value);
  if (number == null || number < (allowZero ? 0 : 1)) {
    return null;
  }
  return number;
}

/// 表紙の下端に重ねる、読書の進み具合の細いバー（一覧のカード用）
///
/// 総ページ数が分からない本では何も表示しない。
class CoverProgressBar extends StatelessWidget {
  const CoverProgressBar({super.key, required this.book});

  final Book book;

  @override
  Widget build(BuildContext context) {
    final progress = book.readingProgress;
    final percent = book.readingProgressPercent;
    if (progress == null || percent == null) {
      return const SizedBox.shrink();
    }

    return LinearProgressIndicator(
      value: progress,
      minHeight: 4,
      // 表紙の上に重ねるため、テーマに関係なく半透明の黒を下地にする
      backgroundColor: Colors.black.withValues(alpha: 0.35),
      semanticsLabel: AppStrings.readingProgress,
      semanticsValue: AppStrings.readingProgressPercent(percent),
    );
  }
}

/// 本の詳細画面の「読書の進み具合」
///
/// バーと「120 / 320ページ（37%）」を表示し、「ページを更新」で読んだページを変えられる。
class ReadingProgressSection extends StatelessWidget {
  const ReadingProgressSection({
    super.key,
    required this.book,
    required this.onUpdatePage,
  });

  final Book book;
  final VoidCallback onUpdatePage;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final progress = book.readingProgress;
    final percent = book.readingProgressPercent;
    final total = book.totalPages;
    final current = book.currentPage;

    final String summary;
    if (total != null && percent != null) {
      summary = AppStrings.readingProgressPages(current ?? 0, total, percent);
    } else if (current != null) {
      summary = AppStrings.readingProgressPagesOnly(current);
    } else {
      summary = AppStrings.readingProgressNoPages;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppStrings.readingProgress, style: textTheme.titleMedium),
        const SizedBox(height: 8),
        if (progress != null && percent != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: colorScheme.surfaceContainerHighest,
              semanticsLabel: AppStrings.readingProgress,
              semanticsValue: AppStrings.readingProgressPercent(percent),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            Expanded(child: Text(summary, style: textTheme.bodyMedium)),
            FilledButton.tonalIcon(
              onPressed: onUpdatePage,
              icon: const Icon(Icons.bookmark_add_outlined, size: 18),
              label: const Text(AppStrings.updateCurrentPage),
            ),
          ],
        ),
        if (total == null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              AppStrings.readingProgressNeedsTotal,
              style: textTheme.bodySmall?.copyWith(color: colorScheme.outline),
            ),
          ),
      ],
    );
  }
}
