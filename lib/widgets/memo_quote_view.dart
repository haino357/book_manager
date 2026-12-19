import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book_memo.dart';
import 'package:material_ui/material_ui.dart';

/// 引用のメモの表示（左に線の付いた引用文、その下にコメント・ページ・章）
class MemoQuoteView extends StatelessWidget {
  const MemoQuoteView({super.key, required this.memo});

  final BookMemo memo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final comment = memo.comment?.trim();
    final section = memo.section?.trim();
    final source = AppStrings.quoteSource(
      page: memo.page,
      section: section == null || section.isEmpty ? null : section,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 写真だけ付けた引用は、引用文が空のことがある
        if (memo.content.trim().isNotEmpty)
          Container(
            padding: const EdgeInsets.only(left: 10, top: 2, bottom: 2),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: colorScheme.primary, width: 3),
              ),
            ),
            child: Text(
              memo.content,
              style: theme.textTheme.bodyMedium,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        if (comment != null && comment.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            comment,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
        if (source.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            source,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.outline,
            ),
          ),
        ],
      ],
    );
  }
}
