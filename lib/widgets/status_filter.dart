import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// ステータスフィルタータブ
class StatusFilter extends ConsumerWidget {
  const StatusFilter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedStatus = ref.watch(selectedStatusFilterProvider);
    final favoriteOnly = ref.watch(favoriteOnlyFilterProvider);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          // お気に入り（ステータスと組み合わせて絞り込める）
          FilterChip(
            avatar: Icon(
              favoriteOnly ? Icons.favorite : Icons.favorite_border,
              size: 18,
              color: Colors.pinkAccent,
            ),
            label: const Text(AppStrings.favorite),
            selected: favoriteOnly,
            showCheckmark: false,
            onSelected: (selected) {
              ref.read(favoriteOnlyFilterProvider.notifier).state = selected;
            },
          ),
          const SizedBox(width: 8),
          const SizedBox(height: 24, child: VerticalDivider(width: 1)),
          const SizedBox(width: 8),
          _FilterChip(
            label: AppStrings.statusAll,
            isSelected: selectedStatus == null,
            onTap: () {
              ref.read(selectedStatusFilterProvider.notifier).state = null;
            },
          ),
          const SizedBox(width: 8),
          ...ReadingStatus.values.map((status) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _FilterChip(
                label: status.displayName,
                isSelected: selectedStatus == status,
                onTap: () {
                  ref.read(selectedStatusFilterProvider.notifier).state =
                      status;
                },
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onTap(),
      selectedColor: colorScheme.primaryContainer,
      checkmarkColor: colorScheme.onPrimaryContainer,
      labelStyle: TextStyle(
        color: isSelected
            ? colorScheme.onPrimaryContainer
            : colorScheme.onSurface,
      ),
    );
  }
}
