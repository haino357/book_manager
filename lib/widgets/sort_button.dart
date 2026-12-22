import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book_sort.dart';
import 'package:book_manager/providers/book_sort_provider.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 本棚の並び替えのボタン（基準と向きをメニューで選ぶ）
class SortButton extends ConsumerWidget {
  const SortButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(bookSortProvider);
    final notifier = ref.read(bookSortProvider.notifier);
    final (ascendingLabel, descendingLabel) = directionLabels(sort.field);

    return PopupMenuButton<_SortChoice>(
      tooltip: AppStrings.sortTooltip(
        fieldLabel(sort.field),
        sort.ascending ? ascendingLabel : descendingLabel,
      ),
      icon: const Icon(Icons.sort),
      onSelected: (choice) => unawaited(switch (choice) {
        _FieldChoice(:final field) => notifier.setField(field),
        _DirectionChoice(:final ascending) => notifier.setAscending(ascending),
      }),
      itemBuilder: (context) => [
        for (final field in BookSortField.values)
          CheckedPopupMenuItem(
            value: _FieldChoice(field),
            checked: sort.field == field,
            child: Text(fieldLabel(field)),
          ),
        const PopupMenuDivider(),
        // 日付・評価は新しい・高い順を上にする
        for (final ascending
            in sort.field.defaultAscending
                ? const [true, false]
                : const [false, true])
          CheckedPopupMenuItem(
            value: _DirectionChoice(ascending),
            checked: sort.ascending == ascending,
            child: Text(ascending ? ascendingLabel : descendingLabel),
          ),
      ],
    );
  }

  /// 基準の表示名
  static String fieldLabel(BookSortField field) => switch (field) {
    BookSortField.createdAt => AppStrings.sortByCreatedAt,
    BookSortField.title => AppStrings.sortByTitle,
    BookSortField.author => AppStrings.sortByAuthor,
    BookSortField.publisher => AppStrings.sortByPublisher,
    BookSortField.rating => AppStrings.sortByRating,
    BookSortField.completedAt => AppStrings.sortByCompletedAt,
    BookSortField.updatedAt => AppStrings.sortByUpdatedAt,
  };

  /// 向きの表示名（昇順, 降順）
  static (String, String) directionLabels(BookSortField field) =>
      switch (field) {
        BookSortField.createdAt ||
        BookSortField.completedAt ||
        BookSortField.updatedAt => (
          AppStrings.sortOldestFirst,
          AppStrings.sortNewestFirst,
        ),
        BookSortField.title ||
        BookSortField.author ||
        BookSortField.publisher => (
          AppStrings.sortTextAscending,
          AppStrings.sortTextDescending,
        ),
        BookSortField.rating => (
          AppStrings.sortLowestFirst,
          AppStrings.sortHighestFirst,
        ),
      };
}

/// メニューで選んだもの
sealed class _SortChoice {
  const _SortChoice();
}

class _FieldChoice extends _SortChoice {
  const _FieldChoice(this.field);
  final BookSortField field;
}

class _DirectionChoice extends _SortChoice {
  const _DirectionChoice(this.ascending);
  final bool ascending;
}
