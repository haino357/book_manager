import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/clock_provider.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/repositories/reading_log_repository.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/utils/reading_reminder.dart';
import 'package:book_manager/widgets/action_snack_bar.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('ReadToday');

/// 本棚の上に出す、連続読書日数と今日読んだか（まだなら「今日読んだ」のボタン）
///
/// ボタンでは、読書中のうち最後に更新した本を記録する（無ければ本を指定しない）。
class ReadTodayBar extends ConsumerWidget {
  const ReadTodayBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streak = ref.watch(readingStreakProvider).valueOrNull;
    final logs = ref.watch(todayReadingLogsProvider).valueOrNull;
    if (streak == null || logs == null) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasRead = logs.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
      // 「今日読んだ」を押しても、下の本の位置が動かないようにする
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Icon(
              Icons.local_fire_department,
              size: 20,
              color: hasRead ? colorScheme.primary : colorScheme.outline,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                streak == 0
                    ? AppStrings.noStreak
                    : AppStrings.streakDays(streak),
                style: theme.textTheme.titleSmall,
              ),
            ),
            const SizedBox(width: 8),
            if (hasRead)
              const _ReadTodayDone()
            else
              FilledButton.tonalIcon(
                onPressed: () => unawaited(
                  _recordToday(
                    context,
                    ref,
                    currentReadingBook(
                      ref.read(booksProvider).valueOrNull ?? const [],
                    ),
                  ),
                ),
                icon: const Icon(Icons.check, size: 18),
                label: const Text(AppStrings.readToday),
              ),
          ],
        ),
      ),
    );
  }
}

/// 本の詳細画面の「今日読んだ」のボタン（この本を今日記録していれば「今日は記録済み」）
class ReadTodayButton extends ConsumerWidget {
  const ReadTodayButton({super.key, required this.book});

  final Book book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(todayReadingLogsProvider).valueOrNull;
    if (logs == null) {
      return const SizedBox.shrink();
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Align(
        alignment: Alignment.centerRight,
        heightFactor: 1,
        child: logs.any((log) => log.bookId == book.id)
            ? const _ReadTodayDone()
            : FilledButton.tonalIcon(
                onPressed: () => unawaited(_recordToday(context, ref, book)),
                icon: const Icon(Icons.check, size: 18),
                label: const Text(AppStrings.readToday),
              ),
      ),
    );
  }
}

/// 「今日は記録済み」の表示
class _ReadTodayDone extends StatelessWidget {
  const _ReadTodayDone();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Text(
            AppStrings.readTodayDone,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// 今日の読書を記録し、「取り消す」付きで知らせる（[book] が null なら本を指定しない）
Future<void> _recordToday(
  BuildContext context,
  WidgetRef ref,
  Book? book,
) async {
  // 記録すると本棚が作り直されるので、先に取っておく
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  // 開いたまま日付が変わっていることがあるので、今日に合わせてから記録する
  ref.read(todayProvider.notifier).refresh();
  final today = ref.read(todayProvider);
  final provider = monthlyReadingLogsProvider(monthKey(today));
  try {
    final log = await container
        .read(provider.notifier)
        .addLog(date: today, bookId: book?.id);
    if (!context.mounted) {
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        actionSnackBar(
          context,
          content: Text(AppStrings.readTodayRecorded(book?.title)),
          actionLabel: AppStrings.undo,
          onPressed: () => unawaited(_undo(container, messenger, log)),
        ),
      );
  } on DuplicateReadingLogException {
    // 続けて押したとき。もう記録してあるので、何もしない
  } on Object catch (e, stackTrace) {
    _log.error('今日の読書の記録に失敗', e, stackTrace);
    messenger.showSnackBar(
      const SnackBar(content: Text(AppStrings.recordFailed)),
    );
  }
}

Future<void> _undo(
  ProviderContainer container,
  ScaffoldMessengerState messenger,
  ReadingLog log,
) async {
  try {
    await container
        .read(monthlyReadingLogsProvider(monthKey(log.date)).notifier)
        .deleteLog(log);
  } on Object catch (e, stackTrace) {
    _log.error('今日の読書の取り消しに失敗', e, stackTrace);
    messenger.showSnackBar(
      const SnackBar(content: Text(AppStrings.logDeleteError)),
    );
  }
}
