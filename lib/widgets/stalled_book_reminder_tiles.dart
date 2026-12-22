import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/clock_provider.dart';
import 'package:book_manager/providers/stalled_book_reminder_provider.dart';
import 'package:book_manager/utils/stalled_book_reminder.dart';
import 'package:book_manager/widgets/notification_settings_parts.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 設定画面の「読みかけの本の通知」（オン・オフと、オンのときの時刻・日数）
class StalledBookReminderTiles extends ConsumerWidget {
  const StalledBookReminderTiles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(stalledBookReminderSettingsProvider);
    final notifier = ref.watch(stalledBookReminderSettingsProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.hourglass_bottom),
          title: const Text(AppStrings.stalledBookReminder),
          subtitle: const Text(AppStrings.stalledBookReminderDescription),
          value: settings.enabled,
          onChanged: (value) => unawaited(
            value
                ? enableNotification(
                    context,
                    ref,
                    () => notifier.setEnabled(enabled: true),
                  )
                : notifier.setEnabled(enabled: false),
          ),
        ),
        if (settings.enabled) ...[
          NotificationTimeTile(
            hour: settings.hour,
            minute: settings.minute,
            onChanged: notifier.setTime,
          ),
          // 読み上げで、もう一方の通知の説明とまとめて読まれないようにする
          Semantics(
            container: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(56, 0, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.stalledBookReminderDays,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final days in StalledBookReminderSettings.dayOptions)
                        ChoiceChip(
                          label: Text(AppStrings.dayCount(days)),
                          showCheckmark: false,
                          selected: settings.days == days,
                          onSelected: (selected) {
                            if (selected) {
                              unawaited(notifier.setDays(days));
                            }
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const NotificationNote(AppStrings.stalledBookReminderRepeat),
                  const SizedBox(height: 4),
                  const _NextReminderNote(),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// 次に通知する日時（通知しないときは、その理由）
class _NextReminderNote extends ConsumerWidget {
  const _NextReminderNote();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders = ref.watch(stalledBookReminderPlanProvider).valueOrNull;
    final books = ref.watch(booksProvider).valueOrNull;
    if (reminders == null || books == null) {
      return const SizedBox.shrink();
    }
    final now = ref.watch(clockProvider)();
    final next = reminders.where((r) => r.at.isAfter(now)).firstOrNull;
    if (next != null) {
      return NotificationNote(AppStrings.notificationNext(next.at));
    }
    return NotificationNote(
      books.any((book) => book.status == ReadingStatus.reading)
          ? AppStrings.stalledBookReminderFinished
          : AppStrings.notificationNoReadingBook,
    );
  }
}
