import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/reading_goal_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 年間・月間の目標冊数を決めるダイアログを開く
Future<void> showReadingGoalDialog(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) => const _ReadingGoalDialog(),
);

class _ReadingGoalDialog extends HookConsumerWidget {
  const _ReadingGoalDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.read(readingGoalsProvider);
    final yearly = useTextEditingController(
      text: goals.yearly?.toString() ?? '',
    );
    final monthly = useTextEditingController(
      text: goals.monthly?.toString() ?? '',
    );

    Future<void> submit() async {
      Navigator.of(context).pop();
      await ref
          .read(readingGoalsProvider.notifier)
          .save(
            yearly: int.tryParse(yearly.text),
            monthly: int.tryParse(monthly.text),
          );
    }

    return AlertDialog(
      title: const Text(AppStrings.readingGoal),
      // キーボードが出て高さが足りないときは、中身をスクロールする
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          _GoalField(
            controller: yearly,
            label: AppStrings.readingGoalYearly,
            hint: AppStrings.readingGoalYearlyHint,
            autofocus: true,
            textInputAction: TextInputAction.next,
          ),
          _GoalField(
            controller: monthly,
            label: AppStrings.readingGoalMonthly,
            hint: AppStrings.readingGoalMonthlyHint,
            textInputAction: TextInputAction.done,
            onSubmitted: submit,
          ),
          Text(
            AppStrings.readingGoalNote,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(onPressed: submit, child: const Text(AppStrings.save)),
      ],
    );
  }
}

class _GoalField extends StatelessWidget {
  const _GoalField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.textInputAction,
    this.autofocus = false,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final TextInputAction textInputAction;
  final bool autofocus;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixText: AppStrings.bookUnit,
        border: const OutlineInputBorder(),
      ),
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(4),
      ],
      textInputAction: textInputAction,
      onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
    );
  }
}
