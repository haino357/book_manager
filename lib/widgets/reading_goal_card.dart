import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/reading_goal_provider.dart';
import 'package:book_manager/providers/statistics_provider.dart';
import 'package:book_manager/utils/reading_goal.dart';
import 'package:book_manager/widgets/reading_goal_dialog.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 目標の期間の表示（例: 「2026年」「12月」）
String readingGoalPeriodLabel(ReadingGoalPeriod period, DateTime now) =>
    switch (period) {
      ReadingGoalPeriod.year => AppStrings.readingGoalYear(now.year),
      ReadingGoalPeriod.month => AppStrings.readingGoalMonth(now.month),
    };

/// 年間・月間の読書目標と、今の進み具合（統計の画面のいちばん上に出す）
class ReadingGoalCard extends HookConsumerWidget {
  const ReadingGoalCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final goals = ref.watch(readingGoalsProvider);
    final datesAsync = ref.watch(completionDatesProvider);

    // アプリを開いたまま月や年が変わったとき、戻ってきたら今の月・年で数え直す
    final resumed = useState(0);
    useOnAppLifecycleStateChange((_, state) {
      if (state == AppLifecycleState.resumed) {
        resumed.value++;
      }
    });
    final now = ref.watch(statisticsClockProvider)();

    void edit() => unawaited(showReadingGoalDialog(context));

    final secondaryStyle = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    AppStrings.readingGoal,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (!goals.isEmpty)
                  IconButton(
                    onPressed: edit,
                    icon: const Icon(Icons.edit, size: 20),
                    color: theme.colorScheme.primary,
                    tooltip: AppStrings.readingGoalEdit,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (goals.isEmpty) ...[
              Text(AppStrings.readingGoalEmpty, style: secondaryStyle),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: edit,
                icon: const Icon(Icons.flag_outlined),
                label: const Text(AppStrings.readingGoalSet),
              ),
            ] else
              datesAsync.when(
                // 本を更新するたびに読み込み中の表示がちらつかないようにする
                skipLoadingOnReload: true,
                data: (dates) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 20,
                  children: [
                    for (final period in ReadingGoalPeriod.values)
                      if (goals.of(period) case final goal?)
                        _GoalProgress(
                          period: period,
                          goal: goal,
                          count: countCompletionsIn(period, dates, now: now),
                          now: now,
                        ),
                  ],
                ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stackTrace) =>
                    Text(AppStrings.completionLoadError, style: secondaryStyle),
              ),
          ],
        ),
      ),
    );
  }
}

/// 1つの目標の進み具合（「2026年　32 / 50冊」とバー、残りの冊数・見込み）
class _GoalProgress extends StatelessWidget {
  const _GoalProgress({
    required this.period,
    required this.goal,
    required this.count,
    required this.now,
  });

  final ReadingGoalPeriod period;
  final int goal;
  final int count;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final achieved = count >= goal;
    final label = readingGoalPeriodLabel(period, now);
    final countText = AppStrings.readingGoalCount(count, goal);
    final projected = period == ReadingGoalPeriod.year
        ? projectYearEndCount(count, now: now)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        // 文字を大きくする設定で1行に入りきらないときは、冊数を次の行に送る
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            children: [
              Text(label, style: theme.textTheme.bodyLarge),
              Text(
                countText,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        // 同じことを上の文字で読み上げるので、バーは読み上げない
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (count / goal).clamp(0, 1).toDouble(),
              minHeight: 8,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ),
        ),
        DefaultTextStyle.merge(
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          child: Wrap(
            spacing: 12,
            children: [
              Text(
                achieved
                    ? AppStrings.readingGoalAchieved
                    : AppStrings.readingGoalRemaining(goal - count),
              ),
              if (projected != null)
                Text(AppStrings.readingGoalPace(projected)),
            ],
          ),
        ),
      ],
    );
  }
}
