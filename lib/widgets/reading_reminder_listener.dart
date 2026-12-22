import 'dart:async';

import 'package:book_manager/providers/clock_provider.dart';
import 'package:book_manager/providers/reading_reminder_provider.dart';
import 'package:book_manager/providers/reading_schedule_provider.dart';
import 'package:book_manager/providers/stalled_book_reminder_provider.dart';
import 'package:book_manager/screens/book_detail_screen.dart';
import 'package:book_manager/services/local_notification_service.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('ReadingReminder');

/// 通知（毎日の読書通知・読みかけの本の通知・読書スケジュール）の予約を最新に保ち、
/// 通知のタップで本の詳細画面を開く
///
/// 設定・予定・本・読書記録が変わったとき、アプリを開いた・戻ってきたときに予約し直す。
/// MaterialApp の builder で全体を包む（[navigatorKey] は MaterialApp に渡したもの）。
class ReadingReminderListener extends HookConsumerWidget {
  const ReadingReminderListener({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(localNotificationServiceProvider);

    // 通知を使えない環境では、読書記録などを読みにいかない
    if (service.isSupported) {
      ref
        ..listen(
          readingReminderPlanProvider,
          (previous, next) => _schedule(
            service,
            NotificationKind.readingReminder,
            next.whenData(toScheduledNotifications),
          ),
        )
        ..listen(
          stalledBookReminderPlanProvider,
          (previous, next) => _schedule(
            service,
            NotificationKind.stalledBook,
            next.whenData(
              (reminders) => toStalledBookNotifications(
                reminders,
                now: ref.read(clockProvider)(),
              ),
            ),
          ),
        )
        ..listen(
          readingSchedulePlanProvider,
          (previous, next) =>
              _schedule(service, NotificationKind.readingSchedule, next),
        );
    }

    useOnAppLifecycleStateChange((previous, state) {
      if (service.isSupported && state == AppLifecycleState.resumed) {
        // 端末の設定での許可の変更や、タイムゾーンの変更に合わせる
        ref
          ..invalidate(stalledBookReminderPlanProvider)
          ..invalidate(readingReminderPlanProvider)
          ..invalidate(readingSchedulesProvider)
          ..invalidate(notificationPermissionProvider);
      }
    });

    useEffect(() {
      if (!service.isSupported) {
        return null;
      }
      final subscription = service.bookTaps().listen(
        (bookId) => openBookDetailFromOutside(navigatorKey, bookId),
        onError: (Object e, StackTrace stackTrace) =>
            _log.error('通知のタップを受け取れなかった', e, stackTrace),
      );
      return subscription.cancel;
    }, [service]);

    return child;
  }

  void _schedule(
    LocalNotificationService service,
    NotificationKind kind,
    AsyncValue<List<ScheduledNotification>> notifications,
  ) {
    if (notifications.isLoading) {
      return;
    }
    if (notifications.hasError) {
      _log.error(
        '通知の予定を作れなかった（${kind.name}）',
        notifications.error,
        notifications.stackTrace,
      );
      return;
    }
    unawaited(_replaceAll(service, kind, notifications.requireValue));
  }

  Future<void> _replaceAll(
    LocalNotificationService service,
    NotificationKind kind,
    List<ScheduledNotification> notifications,
  ) async {
    try {
      await service.replaceAll(kind, notifications);
    } on Object catch (e, stackTrace) {
      _log.error('通知の予約に失敗（${kind.name}）', e, stackTrace);
    }
  }
}
