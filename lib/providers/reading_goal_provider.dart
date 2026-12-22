import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/utils/reading_goal.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// 読書の目標（端末に保存する。バックアップには含めない）
class ReadingGoalsNotifier extends Notifier<ReadingGoals> {
  static const _yearlyKey = 'reading_goal_yearly';
  static const _monthlyKey = 'reading_goal_monthly';

  @override
  ReadingGoals build() {
    final preferences = ref.read(sharedPreferencesProvider);
    return ReadingGoals(
      yearly: preferences.getInt(_yearlyKey),
      monthly: preferences.getInt(_monthlyKey),
    );
  }

  /// 目標を保存する（null・0 なら目標なし）
  Future<void> save({required int? yearly, required int? monthly}) async {
    final goals = ReadingGoals(
      yearly: _normalize(yearly),
      monthly: _normalize(monthly),
    );
    state = goals;
    await _write(_yearlyKey, goals.yearly);
    await _write(_monthlyKey, goals.monthly);
  }

  static int? _normalize(int? goal) => goal == null || goal <= 0 ? null : goal;

  Future<void> _write(String key, int? value) async {
    final preferences = ref.read(sharedPreferencesProvider);
    if (value == null) {
      await preferences.remove(key);
    } else {
      await preferences.setInt(key, value);
    }
  }
}

final readingGoalsProvider =
    NotifierProvider<ReadingGoalsNotifier, ReadingGoals>(
      ReadingGoalsNotifier.new,
    );

/// 目標に届いたお祝いを、もう出したかの記録（端末に保存する）
///
/// 同じ年・月の同じ目標では1度しか出さない。読了を取り消してもう一度読了にしても
/// 出さないが、目標を上げて届いたときはまた出す。
class ReadingGoalCelebrationLog {
  ReadingGoalCelebrationLog(this._ref);

  final Ref _ref;

  /// まだお祝いを出していなければ記録して true を返す
  Future<bool> markCelebrated(
    ReadingGoalPeriod period, {
    required int goal,
    required DateTime now,
  }) async {
    final preferences = _ref.read(sharedPreferencesProvider);
    final key = 'reading_goal_celebrated_${period.name}';
    final value = switch (period) {
      ReadingGoalPeriod.year => '${now.year}:$goal',
      ReadingGoalPeriod.month => '${now.year}-${now.month}:$goal',
    };
    if (preferences.getString(key) == value) {
      return false;
    }
    await preferences.setString(key, value);
    return true;
  }
}

final readingGoalCelebrationLogProvider = Provider<ReadingGoalCelebrationLog>(
  ReadingGoalCelebrationLog.new,
);
