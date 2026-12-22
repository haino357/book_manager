import 'dart:async';
import 'dart:io';

import 'package:book_manager/constants/app_strings.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// 予約する通知の種類
///
/// iOS は、予約をアプリ全体で 64 件までしか持てない。種類を足すときは、
/// [maxCount] の合計が 64 を超えないようにする。
enum NotificationKind {
  /// 毎日の読書通知
  readingReminder(
    idBase: 1000000,
    maxCount: 8,
    channelId: 'reading_reminder',
    channelName: AppStrings.readingReminder,
  ),

  /// 読みかけの本の通知
  stalledBook(
    idBase: 2000000,
    maxCount: 24,
    channelId: 'stalled_book_reminder',
    channelName: AppStrings.stalledBookReminder,
  ),

  /// 読書スケジュール
  readingSchedule(
    idBase: 3000000,
    maxCount: 32,
    channelId: 'reading_schedule',
    channelName: AppStrings.readingSchedule,
  );

  const NotificationKind({
    required this.idBase,
    required this.maxCount,
    required this.channelId,
    required this.channelName,
  });

  /// 通知の ID の始まり（種類ごとに 100 万ずつ使い、ほかの種類の予約と区別する）
  final int idBase;

  /// 一度に予約する件数の上限
  final int maxCount;

  /// Android の通知チャンネル（端末の設定で、種類ごとにオン・オフできる）
  final String channelId;
  final String channelName;

  static const _idRange = 1000000;

  bool owns(int id) => id >= idBase && id < idBase + _idRange;
}

/// 通知のくり返し
enum NotificationRepeat {
  none,
  daily(DateTimeComponents.time),
  weekly(DateTimeComponents.dayOfWeekAndTime);

  const NotificationRepeat([this.components]);

  /// くり返しで合わせる日時の部分（くり返さなければ null）
  final DateTimeComponents? components;
}

/// 予約する通知
class ScheduledNotification {
  const ScheduledNotification({
    required this.number,
    required this.at,
    required this.title,
    required this.body,
    this.bookId,
    this.repeat = NotificationRepeat.none,
  });

  /// 1日に1件までの種類で使う [number]（予約し直したときに、同じ日の通知を置き換える）
  static int numberOfDay(DateTime day) =>
      DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  /// 同じ種類の中での番号（0 以上 100 万未満。同じ番号で予約し直すと置き換わる）
  final int number;
  final DateTime at;
  final String title;
  final String body;

  /// タップで開く本（null ならアプリを開くだけ）
  final String? bookId;

  /// くり返し（[at] は最初に知らせる日時）
  final NotificationRepeat repeat;
}

/// 端末の通知とのやり取り（Android・iOS）。予約は全てここを通す
class LocalNotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<String>.broadcast();
  Future<void>? _initialized;
  Future<void> _lastReplace = Future.value();

  /// この端末で通知を予約できるか
  bool get isSupported => Platform.isAndroid || Platform.isIOS;

  Future<void> _ensureInitialized() => _initialized ??= _initialize();

  Future<void> _initialize() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        // 許可は、設定で通知をオンにしたときに求める
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) =>
          _addTap(response.payload, _taps.add),
    );
  }

  void _addTap(String? payload, void Function(String) add) {
    if (payload != null && payload.isNotEmpty) {
      add(payload);
    }
  }

  /// 通知のタップで開く本の ID（通知からアプリを起動した分も含む）
  Stream<String> bookTaps() => Stream.multi((controller) async {
    final subscription = _taps.stream.listen(controller.add);
    controller.onCancel = subscription.cancel;
    try {
      await _ensureInitialized();
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _addTap(launch?.notificationResponse?.payload, controller.add);
      }
    } on Object catch (e, stackTrace) {
      controller.addError(e, stackTrace);
    }
  });

  /// 使い終わったら呼ぶ
  Future<void> dispose() => _taps.close();

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  /// 通知を許可してもらう（まだ聞いていなければ端末のダイアログを出す）。許可されたら true
  Future<bool> requestPermission() async {
    await _ensureInitialized();
    final granted = Platform.isIOS
        ? await _ios?.requestPermissions(alert: true, sound: true)
        : await _android?.requestNotificationsPermission();
    return granted ?? false;
  }

  /// 通知が許可されているか
  Future<bool> hasPermission() async {
    await _ensureInitialized();
    final granted = Platform.isIOS
        ? (await _ios?.checkPermissions())?.isEnabled
        : await _android?.areNotificationsEnabled();
    return granted ?? false;
  }

  /// 端末の設定の、このアプリの通知の画面を開く
  Future<void> openSettings() async {
    await _ensureInitialized();
    await _plugin.openAppNotificationSettings();
  }

  /// [kind] の予約を [notifications] に置き換える（ほかの種類の予約はそのまま）
  ///
  /// 続けて呼ばれても予約と取り消しが混ざらないよう、呼ばれた順に1つずつ行う。
  Future<void> replaceAll(
    NotificationKind kind,
    List<ScheduledNotification> notifications,
  ) {
    final result = _lastReplace.then((_) => _replaceAll(kind, notifications));
    _lastReplace = result.catchError((Object _) {});
    return result;
  }

  Future<void> _replaceAll(
    NotificationKind kind,
    List<ScheduledNotification> notifications,
  ) async {
    await _ensureInitialized();
    final targets = {
      for (final notification in notifications.take(kind.maxCount))
        kind.idBase + notification.number: notification,
    };
    for (final request in await _plugin.pendingNotificationRequests()) {
      if (kind.owns(request.id) && !targets.containsKey(request.id)) {
        await _plugin.cancel(id: request.id);
      }
    }
    for (final MapEntry(key: id, value: notification) in targets.entries) {
      // 順番を待つあいだに時刻を過ぎたもの（過ぎた時刻の予約は例外になる）
      if (notification.repeat == NotificationRepeat.none &&
          !notification.at.isAfter(DateTime.now())) {
        continue;
      }
      await _plugin.zonedSchedule(
        id: id,
        title: notification.title,
        body: notification.body,
        payload: notification.bookId,
        // 端末の時刻から求めた瞬間を渡すので、タイムゾーンのデータは要らない。
        // くり返しは UTC の時刻でくり返すため、夏時間や別の国への移動でずれるが、
        // アプリを開くと予約し直して端末の時刻に合う
        scheduledDate: tz.TZDateTime.from(notification.at, tz.UTC),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            kind.channelId,
            kind.channelName,
            // 長い書名でも、広げると最後まで読めるようにする
            styleInformation: BigTextStyleInformation(notification.body),
          ),
          iOS: const DarwinNotificationDetails(presentBadge: false),
        ),
        // ぴったりの時刻でなくてよいので、特別な許可（正確なアラーム）の要らない方法にする
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: notification.repeat.components,
      );
    }
  }
}
