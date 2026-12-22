import 'dart:async';

import 'package:book_manager/providers/reading_reminder_provider.dart';
import 'package:book_manager/screens/book_detail_screen.dart';
import 'package:book_manager/services/local_notification_service.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/utils/reading_reminder.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('ReadingReminder');

/// 毎日の読書通知の予約を最新に保ち、通知のタップで本の詳細画面を開く
///
/// 設定・本・読書記録が変わったとき、アプリを開いた・戻ってきたときに予約し直す。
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
      ref.listen(readingReminderPlanProvider, (previous, next) {
        if (next.isLoading) {
          return;
        }
        if (next.hasError) {
          _log.error('読書通知の予定を作れなかった', next.error, next.stackTrace);
          return;
        }
        unawaited(_schedule(service, next.requireValue));
      });
    }

    useOnAppLifecycleStateChange((previous, state) {
      if (service.isSupported && state == AppLifecycleState.resumed) {
        // 端末の設定での許可の変更や、タイムゾーンの変更に合わせる
        ref
          ..invalidate(readingReminderPlanProvider)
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

  Future<void> _schedule(
    LocalNotificationService service,
    List<ReadingReminder> reminders,
  ) async {
    try {
      await service.replaceAll(
        NotificationKind.readingReminder,
        toScheduledNotifications(reminders),
      );
    } on Object catch (e, stackTrace) {
      _log.error('読書通知の予約に失敗', e, stackTrace);
    }
  }
}
