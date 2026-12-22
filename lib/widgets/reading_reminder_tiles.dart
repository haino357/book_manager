import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/reading_reminder_provider.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/utils/reading_reminder.dart';
import 'package:book_manager/widgets/action_snack_bar.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('ReadingReminder');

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
          onChanged: (value) =>
              unawaited(_setEnabled(context, ref, enabled: value)),
        ),
        if (settings.enabled) ...[
          if (ref.watch(notificationPermissionProvider).valueOrNull == false)
            Semantics(container: true, child: const _NotAllowedTile()),
          // 読み上げで、下の曜日や次の通知とまとめて1つのボタンにならないようにする
          Semantics(
            container: true,
            child: ListTile(
              leading: const Icon(Icons.schedule),
              title: const Text(AppStrings.readingReminderTime),
              trailing: Text(
                AppStrings.timeOfDay(settings.hour, settings.minute),
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              onTap: () => unawaited(_pickTime(context, ref, settings)),
            ),
          ),
          Padding(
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
        ],
      ],
    );
  }

  Future<void> _setEnabled(
    BuildContext context,
    WidgetRef ref, {
    required bool enabled,
  }) async {
    final notifier = ref.read(readingReminderSettingsProvider.notifier);
    if (!enabled) {
      await notifier.setEnabled(enabled: false);
      return;
    }
    final service = ref.read(localNotificationServiceProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (await service.requestPermission()) {
        if (context.mounted) {
          ref.invalidate(notificationPermissionProvider);
        }
        await notifier.setEnabled(enabled: true);
        return;
      }
    } on Object catch (e, stackTrace) {
      _log.error('通知の許可を求められなかった', e, stackTrace);
      messenger.showSnackBar(
        const SnackBar(content: Text(AppStrings.readingReminderFailed)),
      );
      return;
    }
    // 前に断っていると端末のダイアログは出ないので、端末の設定へ案内する
    if (context.mounted) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          actionSnackBar(
            context,
            content: const Text(AppStrings.notificationNotAllowed),
            actionLabel: AppStrings.openDeviceSettings,
            onPressed: () => unawaited(service.openSettings()),
          ),
        );
    }
  }

  Future<void> _pickTime(
    BuildContext context,
    WidgetRef ref,
    ReadingReminderSettings settings,
  ) async {
    final notifier = ref.read(readingReminderSettingsProvider.notifier);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: settings.hour, minute: settings.minute),
      helpText: AppStrings.readingReminderTime,
      cancelText: AppStrings.cancel,
      confirmText: AppStrings.save,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) {
      await notifier.setTime(hour: picked.hour, minute: picked.minute);
    }
  }
}

/// 端末の設定で通知が許可されていないことを知らせる（押すと端末の設定を開く）
class _NotAllowedTile extends ConsumerWidget {
  const _NotAllowedTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = Theme.of(context).colorScheme.error;
    return ListTile(
      leading: Icon(Icons.notifications_off_outlined, color: color),
      title: Text(
        AppStrings.notificationNotAllowed,
        style: TextStyle(color: color),
      ),
      subtitle: const Text(AppStrings.openDeviceSettings),
      trailing: const Icon(Icons.open_in_new),
      onTap: () =>
          unawaited(ref.read(localNotificationServiceProvider).openSettings()),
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
      text = AppStrings.readingReminderNext(reminders.first.at);
    } else if (currentReadingBook(books) == null) {
      text = AppStrings.readingReminderNoBook;
    } else {
      text = AppStrings.readingReminderPaused;
    }
    return Text(
      text,
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
  }
}
