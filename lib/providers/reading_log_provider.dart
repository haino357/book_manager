import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/clock_provider.dart';
import 'package:book_manager/repositories/reading_log_repository.dart';
import 'package:book_manager/utils/reading_activity.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// 読書記録リポジトリのプロバイダー
final readingLogRepositoryProvider = Provider<ReadingLogRepository>((ref) {
  return ReadingLogRepository();
});

/// 月の読書記録を管理するNotifier
///
/// 引数は対象月の月初（`DateTime(year, month)`）。同じ月は同じキーになるよう、
/// [monthKey] で正規化してから渡すこと。
class ReadingLogNotifier
    extends FamilyAsyncNotifier<List<ReadingLog>, DateTime> {
  @override
  Future<List<ReadingLog>> build(DateTime arg) async {
    final repository = ref.read(readingLogRepositoryProvider);
    return await repository.getLogsByMonth(arg.year, arg.month);
  }

  /// 読書記録を追加
  Future<ReadingLog> addLog({required DateTime date, String? bookId}) async {
    final repository = ref.read(readingLogRepositoryProvider);
    final log = await repository.addLog(date: date, bookId: bookId);
    _invalidate(date);
    if (bookId != null) {
      // 本の更新日時が変わるので、本棚の並びも取り直す
      ref.invalidate(booksProvider);
    }
    return log;
  }

  /// 読書記録を削除
  Future<void> deleteLog(ReadingLog log) async {
    final repository = ref.read(readingLogRepositoryProvider);
    await repository.deleteLog(log.id);
    _invalidate(log.date);
  }

  void _invalidate(DateTime date) {
    // 対象日がこの月以外でも正しく反映されるよう、対象日の月を再取得する
    final targetMonth = monthKey(date);
    if (targetMonth == arg) {
      ref.invalidateSelf();
    } else {
      ref.invalidate(monthlyReadingLogsProvider(targetMonth));
    }
    ref
      ..invalidate(readingStreakProvider)
      ..invalidate(readingActivityProvider);
  }
}

/// 月の読書記録のプロバイダー（キーは [monthKey] で正規化した月初）
final monthlyReadingLogsProvider =
    AsyncNotifierProvider.family<
      ReadingLogNotifier,
      List<ReadingLog>,
      DateTime
    >(ReadingLogNotifier.new);

/// 連続読書日数のプロバイダー
final readingStreakProvider = FutureProvider<int>((ref) async {
  final repository = ref.read(readingLogRepositoryProvider);
  return await repository.getStreakDays(today: ref.watch(todayProvider));
});

/// 直近1年の日ごとの読んだページ数（統計の「読書アクティビティ」）
final readingActivityProvider = FutureProvider<ReadingActivity>((ref) async {
  final repository = ref.read(readingLogRepositoryProvider);
  final today = ref.watch(todayProvider);
  final logs = await repository.getLogsByDateRange(
    ReadingActivity.firstDayOf(today),
    DateTime(today.year, today.month, today.day + 1),
  );
  return ReadingActivity.of(logs, today: today);
});

/// 今日の読書記録
final todayReadingLogsProvider = FutureProvider<List<ReadingLog>>((ref) async {
  final today = ref.watch(todayProvider);
  final logs = await ref.watch(
    monthlyReadingLogsProvider(monthKey(today)).future,
  );
  return [
    for (final log in logs)
      if (log.date == today) log,
  ];
});

/// 日付を [monthlyReadingLogsProvider] のキー（月初）に変換
DateTime monthKey(DateTime date) => DateTime(date.year, date.month);
