import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/cover_image_provider.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/services/home_widget_service.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/utils/home_widget_data.dart';
import 'package:book_manager/utils/reading_streak.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

const _log = AppLogger('HomeWidget');

/// ホーム画面のウィジェットとのやり取りのプロバイダー（テストでは差し替える）
final homeWidgetServiceProvider = Provider<HomeWidgetService>(
  (ref) => HomeWidgetService(),
);

/// 今の日時（テストでは差し替える）
final homeWidgetClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// 日付が変わったときにウィジェットを描き直す予約の日数
const _scheduledDays = 3;

/// 本と読書記録から、ホーム画面のウィジェットの情報を作り直して描き直す
class HomeWidgetSync {
  HomeWidgetSync(this._ref);

  final Ref _ref;
  var _running = false;
  var _pending = false;
  HomeWidgetData? _last;

  /// 作り直す（作り直しの途中で呼ばれたら、終わってからもう一度だけ作り直す）
  Future<void> sync() async {
    final service = _ref.read(homeWidgetServiceProvider);
    if (!service.isSupported) {
      return;
    }
    if (_running) {
      _pending = true;
      return;
    }
    _running = true;
    try {
      do {
        _pending = false;
        await _syncOnce(service);
      } while (_pending);
    } on Object catch (e, stackTrace) {
      _log.error('ウィジェットの更新に失敗', e, stackTrace);
    } finally {
      _running = false;
    }
  }

  Future<void> _syncOnce(HomeWidgetService service) async {
    final books = await _ref.read(booksProvider.future);
    final dates = await _ref.read(readingLogRepositoryProvider).getReadDates();
    final today = _ref.read(homeWidgetClockProvider)();
    final data = buildHomeWidgetData(
      books: books,
      streakDays: calculateStreak(dates, today: today),
      lastReadDate: lastReadDateOf(dates, today: today),
    );
    if (data != _last) {
      await service.saveData(data.toWidgetMap());
      if (data.coverUrl != _last?.coverUrl ||
          data.coverImage != _last?.coverImage ||
          _last == null) {
        final coverImage = data.coverImage;
        await service.saveCover(
          url: data.coverUrl,
          file: coverImage == null
              ? null
              : await _ref.read(coverImageStorageProvider).fileOf(coverImage),
        );
      }
      await service.update();
      _last = data;
    }
    // 「今日読んだか」はウィジェット側で日付から決めるので、0 時に描き直してもらう
    final midnight = DateTime(today.year, today.month, today.day);
    await service.scheduleUpdates([
      for (var i = 1; i <= _scheduledDays; i++)
        midnight.add(Duration(days: i, seconds: 5)),
    ]);
  }
}

/// ホーム画面のウィジェットを作り直す処理のプロバイダー
final homeWidgetSyncProvider = Provider<HomeWidgetSync>(HomeWidgetSync.new);
