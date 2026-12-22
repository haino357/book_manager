import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/reading_reminder_provider.dart';
import 'package:book_manager/providers/stalled_book_reminder_provider.dart';
import 'package:book_manager/utils/reading_reminder.dart';
import 'package:book_manager/widgets/notification_settings_parts.dart';
import 'package:book_manager/widgets/stalled_book_reminder_tiles.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 設定画面の「通知」の中身
class NotificationSettingsTiles extends ConsumerWidget {
  const NotificationSettingsTiles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled =
        ref.watch(readingReminderSettingsProvider.select((s) => s.enabled)) ||
        ref.watch(stalledBookReminderSettingsProvider.select((s) => s.enabled));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (enabled &&
            ref.watch(notificationPermissionProvider).valueOrNull == false)
          const NotificationNotAllowedTile(),
        const ReadingReminderTiles(),
        const StalledBookReminderTiles(),
      ],
    );
  }
}

/// 設定画面の「毎日の読書通知」（オン・オフと、オンのときの時刻・曜日）
class ReadingReminderTiles extends ConsumerWidget {
  const ReadingReminderTiles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(readingReminderSettingsProvider);
    final notifier = ref.watch(readingReminderSettingsProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.notifications_outlined),
          title: const Text(AppStrings.readingReminder),
          subtitle: const Text(AppStrings.readingReminderDescription),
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
                    AppStrings.readingReminderWeekdays,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final (index, label)
                          in AppStrings.weekdayLabels.indexed)
                        FilterChip(
                          label: Text(label),
                          showCheckmark: false,
                          selected: settings.weekdays.contains(index + 1),
                          onSelected: (_) =>
                              unawaited(notifier.toggleWeekday(index + 1)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const _NextReminderText(),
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
class _NextReminderText extends ConsumerWidget {
  const _NextReminderText();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders = ref.watch(readingReminderPlanProvider).valueOrNull;
    final books = ref.watch(booksProvider).valueOrNull;
    if (reminders == null || books == null) {
      return const SizedBox.shrink();
    }
    final String text;
    if (reminders.isNotEmpty) {
      text = AppStrings.notificationNext(reminders.first.at);
    } else if (currentReadingBook(books) == null) {
      text = AppStrings.notificationNoReadingBook;
    } else {
      text = AppStrings.readingReminderPaused;
    }
    return NotificationNote(text);
  }
}
