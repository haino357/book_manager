import 'package:book_manager/models/reading_schedule.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/clock_provider.dart';
import 'package:book_manager/repositories/reading_schedule_repository.dart';
import 'package:book_manager/services/local_notification_service.dart';
import 'package:book_manager/utils/reading_schedule_plan.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// 読書の予定のリポジトリのプロバイダー
final readingScheduleRepositoryProvider = Provider<ReadingScheduleRepository>(
  (ref) => ReadingScheduleRepository(),
);

/// 端末に予約できる件数を超えるため、予定をオンにできない
class ReadingScheduleLimitException implements Exception {
  const ReadingScheduleLimitException();
}

/// 読書の予定のリストを管理するNotifier
class ReadingSchedulesNotifier extends AsyncNotifier<List<ReadingSchedule>> {
  @override
  Future<List<ReadingSchedule>> build() =>
      ref.read(readingScheduleRepositoryProvider).getAll();

  /// 予定を保存する（まだ保存していなければ追加する）
  ///
  /// 予約できる件数を超えるときは [ReadingScheduleLimitException] を投げる。
  Future<void> save(ReadingSchedule schedule) async {
    await _checkLimit(schedule);
    final repository = ref.read(readingScheduleRepositoryProvider);
    if (schedule.id == 0) {
      await repository.add(schedule);
    } else {
      await repository.update(schedule);
    }
    ref.invalidateSelf();
  }

  /// 予定のオン・オフを変える
  ///
  /// 予約できる件数を超えるときは [ReadingScheduleLimitException] を投げる。
  Future<void> setEnabled(
    ReadingSchedule schedule, {
    required bool enabled,
  }) async {
    await _checkLimit(schedule.copyWith(isEnabled: enabled));
    await ref
        .read(readingScheduleRepositoryProvider)
        .setEnabled(schedule.id, enabled: enabled);
    ref.invalidateSelf();
  }

  /// 予定を削除する
  Future<void> delete(int id) async {
    await ref.read(readingScheduleRepositoryProvider).delete(id);
    ref.invalidateSelf();
  }

  Future<void> _checkLimit(ReadingSchedule schedule) async {
    final now = ref.read(clockProvider)();
    final needed = scheduleReservationCount(schedule, now);
    if (needed == 0) {
      return;
    }
    final others = (await future)
        .where((other) => other.id != schedule.id)
        .fold(0, (sum, s) => sum + scheduleReservationCount(s, now));
    if (others + needed > NotificationKind.readingSchedule.maxCount) {
      throw const ReadingScheduleLimitException();
    }
  }
}

final readingSchedulesProvider =
    AsyncNotifierProvider<ReadingSchedulesNotifier, List<ReadingSchedule>>(
      ReadingSchedulesNotifier.new,
    );

/// 読書の予定で予約する通知（予定・本が変わると作り直す）
final readingSchedulePlanProvider = FutureProvider<List<ScheduledNotification>>(
  (ref) async {
    final schedules = await ref.watch(readingSchedulesProvider.future);
    if (schedules.every((schedule) => !schedule.isEnabled)) {
      return const [];
    }
    return planScheduleNotifications(
      schedules: schedules,
      books: await ref.watch(booksProvider.future),
      now: ref.read(clockProvider)(),
    );
  },
);
