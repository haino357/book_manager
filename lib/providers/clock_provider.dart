import 'package:book_manager/models/reading_log.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 今の日時（テストでは差し替える）
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// 今日の日付（アプリに戻ったときに日付が変わっていれば、新しい日付になる）
class TodayNotifier extends Notifier<DateTime> {
  @override
  DateTime build() {
    final listener = AppLifecycleListener(onResume: refresh);
    ref.onDispose(listener.dispose);
    return _today();
  }

  /// 今の日付に合わせる（同じ日付なら何も起きない）
  void refresh() => state = _today();

  DateTime _today() => ReadingLog.normalizeDate(ref.read(clockProvider)());
}

final todayProvider = NotifierProvider<TodayNotifier, DateTime>(
  TodayNotifier.new,
);
