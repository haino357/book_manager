import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/widgets/book_cover_image.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_ui/material_ui.dart';

/// 本を選ぶシートの結果（[bookId] が null なら本を指定しない）
class BookPickResult {
  const BookPickResult({this.bookId});

  final String? bookId;
}

/// 表紙を並べて本を選ぶシートを開く（閉じただけなら null）
///
/// 読書中・積読・読了の本を、この順に見出しを付けて並べる（未購入の本は読めないため出さない）。
/// [disabledBookIds] の本（null は「本を指定しない」）は「記録済み」として選べなくする。
Future<BookPickResult?> showBookPickerSheet(
  BuildContext context, {
  required String title,
  required String actionLabel,
  required List<Book> books,
  Set<String?> disabledBookIds = const {},
  String? initialBookId,
}) {
  return showModalBottomSheet<BookPickResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 1,
      builder: (context, scrollController) => BookPickerSheet(
        title: title,
        actionLabel: actionLabel,
        books: books,
        disabledBookIds: disabledBookIds,
        initialBookId: initialBookId,
        scrollController: scrollController,
      ),
    ),
  );
}

/// 表紙を並べて本を選ぶシートの中身
class BookPickerSheet extends HookWidget {
  const BookPickerSheet({
    super.key,
    required this.title,
    required this.actionLabel,
    required this.books,
    this.disabledBookIds = const {},
    this.initialBookId,
    this.scrollController,
  });

  final String title;
  final String actionLabel;
  final List<Book> books;

  /// 選べない本の ID（null は「本を指定しない」。同じ日にすでに記録した本など）
  final Set<String?> disabledBookIds;

  /// 初めに選んでおく本（null は「本を指定しない」）
  final String? initialBookId;
  final ScrollController? scrollController;

  /// 並べるステータスと順番
  static const sections = [
    ReadingStatus.reading,
    ReadingStatus.tsundoku,
    ReadingStatus.completed,
  ];

  @override
  Widget build(BuildContext context) {
    // 選んだもの（null は何も選んでいない。中の bookId が null なら「本を指定しない」）
    final selection = useState<({String? bookId})?>(
      disabledBookIds.contains(initialBookId) ? null : (bookId: initialBookId),
    );
    bool isSelected(String? bookId) =>
        selection.value != null && selection.value!.bookId == bookId;
    final query = useState('');
    final theme = Theme.of(context);

    final normalizedQuery = query.value.trim().toLowerCase();
    bool matches(Book book) =>
        normalizedQuery.isEmpty ||
        book.title.toLowerCase().contains(normalizedQuery) ||
        book.author.toLowerCase().contains(normalizedQuery);
    final grouped = {
      for (final status in sections)
        status: books.where((b) => b.status == status && matches(b)).toList(),
    };
    final hasResults = grouped.values.any((list) => list.isNotEmpty);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            decoration: InputDecoration(
              hintText: AppStrings.searchHint,
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              contentPadding: EdgeInsets.zero,
              isDense: true,
            ),
            onChanged: (value) => query.value = value,
          ),
        ),
        Expanded(
          child: CustomScrollView(
            controller: scrollController,
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: _NoBookTile(
                    selected: isSelected(null),
                    recorded: disabledBookIds.contains(null),
                    onTap: () => selection.value = (bookId: null),
                  ),
                ),
              ),
              for (final status in sections)
                if (grouped[status]!.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Text(
                        AppStrings.bookPickerSection(
                          status.displayName,
                          grouped[status]!.length,
                        ),
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverGrid.builder(
                      gridDelegate:
                          // スマホで3列。広いときは、表紙が大きくなりすぎないよう列を増やす
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 130,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            // 表紙（2:3）と、その下のタイトル2行
                            childAspectRatio: 0.54,
                          ),
                      itemCount: grouped[status]!.length,
                      itemBuilder: (context, index) {
                        final book = grouped[status]![index];
                        return _CoverTile(
                          book: book,
                          selected: isSelected(book.id),
                          recorded: disabledBookIds.contains(book.id),
                          onTap: () => selection.value = (bookId: book.id),
                        );
                      },
                    ),
                  ),
                ],
              if (!hasResults)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      normalizedQuery.isEmpty
                          ? AppStrings.bookPickerEmpty
                          : AppStrings.noSearchResults,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
            ],
          ),
        ),
        const Divider(height: 1),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(AppStrings.cancel),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: selection.value == null
                      ? null
                      : () => Navigator.of(
                          context,
                        ).pop(BookPickResult(bookId: selection.value!.bookId)),
                  child: Text(actionLabel),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 「本を指定しない」の項目
class _NoBookTile extends StatelessWidget {
  const _NoBookTile({
    required this.selected,
    required this.recorded,
    required this.onTap,
  });

  final bool selected;

  /// この日にすでに「本の指定なし」で記録している（選べない）
  final bool recorded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(
        selected ? Icons.check_circle : Icons.radio_button_unchecked,
        color: selected ? colorScheme.primary : colorScheme.outline,
      ),
      title: const Text(AppStrings.doNotSpecifyBook),
      subtitle: recorded ? const Text(AppStrings.alreadyRecorded) : null,
      selected: selected,
      enabled: !recorded,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onTap: onTap,
    );
  }
}

/// 表紙とタイトルの項目（選ぶと枠とチェックが付く）
class _CoverTile extends StatelessWidget {
  const _CoverTile({
    required this.book,
    required this.selected,
    required this.recorded,
    required this.onTap,
  });

  final Book book;
  final bool selected;

  /// この日にすでに記録している（選べない）
  final bool recorded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      enabled: !recorded,
      label: recorded ? AppStrings.alreadyRecordedBook(book.title) : book.title,
      excludeSemantics: true,
      child: InkWell(
        onTap: recorded ? null : onTap,
        borderRadius: BorderRadius.circular(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 2 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Opacity(
                      // 記録済みの本は薄くして、選べないことを示す
                      opacity: recorded ? 0.4 : 1,
                      child: BookCoverImage(book: book, iconSize: 28),
                    ),
                  ),
                  if (recorded)
                    Positioned(
                      left: 4,
                      right: 4,
                      bottom: 4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colorScheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            AppStrings.alreadyRecorded,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: colorScheme.onSecondaryContainer,
                                ),
                          ),
                        ),
                      ),
                    ),
                  // 選んだ本は枠で囲む
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: selected
                            ? colorScheme.primary
                            : colorScheme.outlineVariant,
                        width: selected ? 3 : 1,
                      ),
                    ),
                  ),
                  if (selected)
                    Positioned(
                      right: 4,
                      top: 4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colorScheme.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: Icon(
                            Icons.check,
                            size: 18,
                            color: colorScheme.onPrimary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              book.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontWeight: selected ? FontWeight.bold : null,
                color: selected ? colorScheme.primary : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
