import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/utils/auto_reading_log.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

const _log = AppLogger('AutoReadingLog');

/// 本の更新から読書記録を自動で付けるか（端末に保存する。初期値はオン）
class AutoReadingLogEnabledNotifier extends Notifier<bool> {
  static const _key = 'auto_reading_log';

  @override
  bool build() => ref.read(sharedPreferencesProvider).getBool(_key) ?? true;

  /// オン・オフを変えて保存する
  Future<void> setEnabled({required bool enabled}) async {
    state = enabled;
    await ref.read(sharedPreferencesProvider).setBool(_key, enabled);
  }
}

final autoReadingLogEnabledProvider =
    NotifierProvider<AutoReadingLogEnabledNotifier, bool>(
      AutoReadingLogEnabledNotifier.new,
    );

/// 自動で読書記録を付けたこと（画面で「カレンダーに記録しました」を出すのに使う）
class AutoReadingLogEvent {
  const AutoReadingLogEvent(this.logs);

  /// 付けた記録
  final List<ReadingLog> logs;
}

/// 最後に自動で読書記録を付けたこと（付けるたびに新しい値になる）
final autoReadingLogEventProvider = StateProvider<AutoReadingLogEvent?>(
  (ref) => null,
);

/// 本の更新から読書カレンダーに自動で記録を付ける・消す
class AutoReadingLogger {
  AutoReadingLogger(this._ref);

  final Ref _ref;

  /// 更新前と更新後の本をくらべて記録を付ける・消す
  ///
  /// 失敗しても本の更新は済んでいるため、例外は投げずにログに残す。
  Future<void> record(
    Book before,
    Book after, {
    bool isReRead = false,
    DateTime? today,
  }) async {
    try {
      if (!_ref.read(autoReadingLogEnabledProvider)) {
        return;
      }
      final changes = autoReadingLogChanges(
        before,
        after,
        today: today ?? DateTime.now(),
        isReRead: isReRead,
      );
      if (changes.isEmpty) {
        return;
      }
      final repository = _ref.read(readingLogRepositoryProvider);
      // 日ごとに足すページ数（負なら引く）
      final pages = {...changes.pages};
      if (changes.movePages case final move?) {
        final moved = await repository.getAutoLogPages(
          date: move.from,
          bookId: after.id,
        );
        pages[move.to] = (pages[move.to] ?? 0) + moved;
      }
      if (changes.remove.isNotEmpty) {
        await repository.deleteAutoLogs(
          bookId: after.id,
          dates: changes.remove,
        );
      }
      if (changes.removeIfNoPages.isNotEmpty) {
        await repository.deleteAutoLogs(
          bookId: after.id,
          dates: changes.removeIfNoPages,
          keepWithPages: true,
        );
      }
      final added = <ReadingLog>[];
      for (final date in changes.add) {
        final read = pages.remove(date) ?? 0;
        final log = await repository.addAutoLog(
          date: date,
          bookId: after.id,
          pages: read > 0 ? read : null,
        );
        if (log != null) {
          added.add(log);
        } else if (read < 0) {
          await repository.addPages(date: date, bookId: after.id, pages: read);
        }
      }
      // 記録を付けない日の分は、すでにある記録から引くだけ（入力の直し）
      for (final MapEntry(key: date, value: read) in pages.entries) {
        await repository.addPages(date: date, bookId: after.id, pages: read);
      }
      _refresh({
        ...changes.add,
        ...changes.remove,
        ...changes.removeIfNoPages,
        ...changes.pages.keys,
      });
      if (added.isNotEmpty) {
        _log.info('読書記録を自動で付けた（${after.id}、${added.length}件）');
        _ref.read(autoReadingLogEventProvider.notifier).state =
            AutoReadingLogEvent(added);
      }
    } catch (e, stackTrace) {
      _log.error('読書記録の自動記録に失敗', e, stackTrace);
    }
  }

  /// 自動で付けた記録を取り消す（「取り消す」ボタン）
  Future<void> undo(AutoReadingLogEvent event) async {
    final repository = _ref.read(readingLogRepositoryProvider);
    for (final log in event.logs) {
      await repository.deleteLog(log.id);
    }
    _refresh(event.logs.map((log) => log.date));
  }

  /// 記録を変えた日の月と、連続読書日数を読み直す
  void _refresh(Iterable<DateTime> dates) {
    for (final month in {for (final date in dates) monthKey(date)}) {
      _ref.invalidate(monthlyReadingLogsProvider(month));
    }
    _ref
      ..invalidate(readingStreakProvider)
      ..invalidate(readingActivityProvider);
  }
}

final autoReadingLoggerProvider = Provider<AutoReadingLogger>(
  AutoReadingLogger.new,
);
