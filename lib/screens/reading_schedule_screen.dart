import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_schedule.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/clock_provider.dart';
import 'package:book_manager/providers/reading_reminder_provider.dart';
import 'package:book_manager/providers/reading_schedule_provider.dart';
import 'package:book_manager/screens/reading_schedule_form_screen.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/utils/reading_schedule_plan.dart';
import 'package:book_manager/widgets/notification_settings_parts.dart';
import 'package:book_manager/widgets/readable_width.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('ReadingSchedule');

/// 読書スケジュールの一覧画面
class ReadingScheduleScreen extends ConsumerWidget {
  const ReadingScheduleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedulesAsync = ref.watch(readingSchedulesProvider);
    final books = ref.watch(booksProvider).valueOrNull ?? const <Book>[];
    final booksById = {for (final book in books) book.id: book};

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.readingSchedule),
        centerTitle: true,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add),
        label: const Text(AppStrings.addReadingSchedule),
      ),
      body: schedulesAsync.when(
        data: (schedules) {
          if (schedules.isEmpty) {
            return const _EmptyState();
          }
          final notAllowed =
              schedules.any((schedule) => schedule.isEnabled) &&
              ref.watch(notificationPermissionProvider).valueOrNull == false;
          return ReadableWidth(
            builder: (context, margin) => ListView(
              // FAB と最後の予定が重ならないよう下に余白を取る
              padding: margin + const EdgeInsets.only(bottom: 88),
              children: [
                if (notAllowed) const NotificationNotAllowedTile(),
                for (final schedule in schedules)
                  _ScheduleTile(
                    schedule: schedule,
                    book: booksById[schedule.bookId],
                    onTap: () => _openForm(context, schedule),
                  ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) =>
            Center(child: Text(AppStrings.errorOccurredWithDetail(error))),
      ),
    );
  }

  void _openForm(BuildContext context, [ReadingSchedule? schedule]) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => ReadingScheduleFormScreen(schedule: schedule),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 88),
        child: Column(
          children: [
            Icon(
              Icons.event_note_outlined,
              size: 80,
              color: colorScheme.outlineVariant,
            ),
            const SizedBox(height: 16),
            Text(
              AppStrings.noReadingSchedules,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Text(
              AppStrings.noReadingSchedulesGuide,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: colorScheme.outline),
            ),
          ],
        ),
      ),
    );
  }
}

/// 予定1件（押すと編集、スイッチでオン・オフ）
class _ScheduleTile extends ConsumerWidget {
  const _ScheduleTile({
    required this.schedule,
    required this.book,
    required this.onTap,
  });

  final ReadingSchedule schedule;
  final Book? book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOver =
        nextScheduleTime(schedule, ref.watch(clockProvider)()) == null;
    final minutes = schedule.durationMinutes;
    final isOn = schedule.isEnabled && !isOver;
    final date = schedule.date;
    final day = date == null
        ? AppStrings.weekdaysLabel(schedule.weekdays)
        : AppStrings.dateWithWeekday(date);
    final time = AppStrings.timeOfDay(schedule.hour, schedule.minute);
    return ListTile(
      leading: Icon(
        isOn ? Icons.notifications_outlined : Icons.notifications_off_outlined,
      ),
      title: Text(schedule.title),
      subtitle: Text(
        [
          [
            '$day $time',
            if (minutes != null) AppStrings.minutes(minutes),
            if (isOver) AppStrings.readingScheduleOver,
          ].join('・'),
          if (book case final book?) AppStrings.bookTitleQuoted(book.title),
        ].join('\n'),
      ),
      trailing: Semantics(
        label: AppStrings.readingScheduleSwitch(schedule.title),
        child: Switch(
          value: isOn,
          // 過ぎた予定は、日時を変えるまでオンにできない
          onChanged: isOver
              ? null
              : (value) => unawaited(_setEnabled(context, ref, enabled: value)),
        ),
      ),
      onTap: onTap,
    );
  }

  Future<void> _setEnabled(
    BuildContext context,
    WidgetRef ref, {
    required bool enabled,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(readingSchedulesProvider.notifier);
    Future<void> save() async {
      try {
        await notifier.setEnabled(schedule, enabled: enabled);
      } on ReadingScheduleLimitException {
        messenger.showSnackBar(
          const SnackBar(content: Text(AppStrings.readingScheduleLimit)),
        );
      } on Object catch (e, stackTrace) {
        _log.error('読書の予定のオン・オフを変えられなかった', e, stackTrace);
        messenger.showSnackBar(
          const SnackBar(content: Text(AppStrings.readingScheduleSaveError)),
        );
      }
    }

    await (enabled ? enableNotification(context, ref, save) : save());
  }
}
