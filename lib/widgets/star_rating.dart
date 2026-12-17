import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:material_ui/material_ui.dart';

/// 星評価ウィジェット
///
/// [onChanged] を渡すとタップで評価を変更できる。
/// 現在の評価と同じ星をタップすると評価をクリア（null）する。
/// [onChanged] が null の場合は表示専用。
class StarRating extends StatelessWidget {
  const StarRating({
    super.key,
    required this.rating,
    this.onChanged,
    this.size = 32,
    this.color,
  });

  final int? rating;
  final ValueChanged<int?>? onChanged;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final starColor = color ?? Colors.amber;
    final current = rating ?? 0;

    return Semantics(
      label: rating != null
          ? AppStrings.ratingSemantics(rating!, Book.maxRating)
          : AppStrings.unrated,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(Book.maxRating, (index) {
          final value = index + 1;
          final icon = Icon(
            value <= current ? Icons.star : Icons.star_border,
            size: size,
            color: value <= current
                ? starColor
                : Theme.of(context).colorScheme.outlineVariant,
          );
          if (onChanged == null) {
            return icon;
          }
          return IconButton(
            key: ValueKey('star_rating_$value'),
            onPressed: () => onChanged!(value == rating ? null : value),
            icon: icon,
            tooltip: '$value',
            padding: EdgeInsets.zero,
            constraints: BoxConstraints(
              minWidth: size + 8,
              minHeight: size + 8,
            ),
          );
        }),
      ),
    );
  }
}
