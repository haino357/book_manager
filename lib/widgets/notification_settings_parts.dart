import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/reading_reminder_provider.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/widgets/action_snack_bar.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('NotificationSettings');

/// 通知を許可してもらい、許可されたら [enable] を呼ぶ
///
/// 許可されなければ、端末の設定へ案内する。
Future<void> enableNotification(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function() enable,
) async {
  final service = ref.read(localNotificationServiceProvider);
  final messenger = ScaffoldMessenger.of(context);
  try {
    if (await service.requestPermission()) {
      if (context.mounted) {
        ref.invalidate(notificationPermissionProvider);
      }
      await enable();
      return;
    }
  } on Object catch (e, stackTrace) {
    _log.error('通知の許可を求められなかった', e, stackTrace);
    messenger.showSnackBar(
      const SnackBar(content: Text(AppStrings.notificationSettingFailed)),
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

/// 端末の設定で通知が許可されていないことを知らせる（押すと端末の設定を開く）
class NotificationNotAllowedTile extends ConsumerWidget {
  const NotificationNotAllowedTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = Theme.of(context).colorScheme.error;
    return Semantics(
      container: true,
      child: ListTile(
        leading: Icon(Icons.notifications_off_outlined, color: color),
        title: Text(
          AppStrings.notificationNotAllowed,
          style: TextStyle(color: color),
        ),
        subtitle: const Text(AppStrings.openDeviceSettings),
        trailing: const Icon(Icons.open_in_new),
        onTap: () => unawaited(
          ref.read(localNotificationServiceProvider).openSettings(),
        ),
      ),
    );
  }
}

/// 通知する時刻（押すと選び直せる）
class NotificationTimeTile extends StatelessWidget {
  const NotificationTimeTile({
    super.key,
    required this.hour,
    required this.minute,
    required this.onChanged,
  });

  final int hour;
  final int minute;
  final Future<void> Function({required int hour, required int minute})
  onChanged;

  @override
  Widget build(BuildContext context) {
    // 読み上げで、下の項目とまとめて1つのボタンにならないようにする
    return Semantics(
      container: true,
      child: ListTile(
        leading: const Icon(Icons.schedule),
        title: const Text(AppStrings.notificationTime),
        trailing: Text(
          AppStrings.timeOfDay(hour, minute),
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        onTap: () => unawaited(_pickTime(context)),
      ),
    );
  }

  Future<void> _pickTime(BuildContext context) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: hour, minute: minute),
      helpText: AppStrings.notificationTime,
      cancelText: AppStrings.cancel,
      confirmText: AppStrings.save,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) {
      await onChanged(hour: picked.hour, minute: picked.minute);
    }
  }
}

/// 次の通知の日時や、通知しない理由などの小さな説明
class NotificationNote extends StatelessWidget {
  const NotificationNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
  }
}

/// 曜日を選ぶボタン（1 = 月曜 〜 7 = 日曜）
class WeekdayChips extends StatelessWidget {
  const WeekdayChips({
    super.key,
    required this.weekdays,
    required this.onToggle,
  });

  /// 選んでいる曜日
  final Set<int> weekdays;

  /// 押した曜日を渡す
  final ValueChanged<int> onToggle;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 4,
      children: [
        for (final (index, label) in AppStrings.weekdayLabels.indexed)
          FilterChip(
            label: Text(label),
            showCheckmark: false,
            // スマートフォンの幅で、7つが1行に収まるように詰める
            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
            visualDensity: const VisualDensity(horizontal: -2),
            selected: weekdays.contains(index + 1),
            onSelected: (_) => onToggle(index + 1),
          ),
      ],
    );
  }
}
