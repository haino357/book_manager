import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/reading_goal_provider.dart';
import 'package:book_manager/providers/statistics_provider.dart';
import 'package:book_manager/utils/reading_goal.dart';
import 'package:book_manager/widgets/reading_goal_card.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// お祝いを出しておく時間
const readingGoalCelebrationDuration = Duration(seconds: 6);

/// 本を読み終えて読書の目標に届いたら、画面の上にお祝いを1度だけ出す
///
/// どの画面で読了にしても出るよう、MaterialApp の builder で全体を包む。
/// 読了にした画面は保存のあとすぐ閉じることがあり、ダイアログだと代わりに
/// 閉じられてしまうため、Navigator の外に重ねて出す。
class ReadingGoalCelebration extends HookConsumerWidget {
  const ReadingGoalCelebration({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = useState(const <String>[]);

    Future<void> celebrate(List<DateTime> before, List<DateTime> after) async {
      final now = ref.read(statisticsClockProvider)();
      final goals = ref.read(readingGoalsProvider);
      final log = ref.read(readingGoalCelebrationLogProvider);
      final reached = <String>[];
      for (final period in newlyReachedPeriods(
        before: before,
        after: after,
        goals: goals,
        now: now,
      )) {
        final goal = goals.of(period)!;
        if (await log.markCelebrated(period, goal: goal, now: now)) {
          reached.add(
            AppStrings.readingGoalReached(
              readingGoalPeriodLabel(period, now),
              goal,
            ),
          );
        }
      }
      if (reached.isNotEmpty && context.mounted) {
        messages.value = reached;
      }
    }

    ref.listen(completionDatesProvider, (previous, next) {
      final before = previous?.valueOrNull;
      final after = next.valueOrNull;
      // 最初の読み込みでは出さない（読み終えて冊数が増えたときだけ）
      if (before != null && after != null && !identical(before, after)) {
        unawaited(celebrate(before, after));
      }
    });

    // スクリーンリーダーなどを使っているときは、読み終える前に消えないよう残す
    final keepOpen = MediaQuery.accessibleNavigationOf(context);
    useEffect(() {
      if (messages.value.isEmpty || keepOpen) {
        return null;
      }
      final timer = Timer(
        readingGoalCelebrationDuration,
        () => messages.value = const [],
      );
      return timer.cancel;
    }, [messages.value, keepOpen]);

    return Stack(
      children: [
        child,
        if (messages.value.isNotEmpty)
          Align(
            alignment: Alignment.topCenter,
            child: SafeArea(
              child: _CelebrationCard(
                messages: messages.value,
                onClose: () => messages.value = const [],
              ),
            ),
          ),
      ],
    );
  }
}

class _CelebrationCard extends StatelessWidget {
  const _CelebrationCard({required this.messages, required this.onClose});

  final List<String> messages;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onPrimaryContainer;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (value - 1) * 24),
          child: child,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Semantics(
            container: true,
            liveRegion: true,
            child: Material(
              elevation: 6,
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                child: Row(
                  children: [
                    Icon(Icons.emoji_events, size: 32, color: color),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            AppStrings.readingGoalCongratulations,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: color,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          for (final message in messages)
                            Text(
                              message,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: color,
                              ),
                            ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: onClose,
                      style: TextButton.styleFrom(foregroundColor: color),
                      child: const Text(AppStrings.close),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
