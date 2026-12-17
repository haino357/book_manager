import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/utils/reading_streak.dart';

/// 読書記録のリポジトリ（データアクセス層）
class ReadingLogRepository {
  ReadingLogRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper();
  final DatabaseHelper _dbHelper;

  /// 読書記録を追加
  Future<ReadingLog> addLog({required DateTime date, String? bookId}) async {
    final normalizedDate = ReadingLog.normalizeDate(date);
    final now = DateTime.now();
    final id = await _dbHelper.insertReadingLog({
      'date': normalizedDate.millisecondsSinceEpoch,
      'book_id': bookId,
      'created_at': now.millisecondsSinceEpoch,
    });
    return ReadingLog(
      id: id,
      date: normalizedDate,
      bookId: bookId,
      createdAt: now,
    );
  }

  /// 月単位で読書記録を取得
  Future<List<ReadingLog>> getLogsByMonth(int year, int month) async {
    // DateTime は 13 月を翌年 1 月として扱う
    return getLogsByDateRange(DateTime(year, month), DateTime(year, month + 1));
  }

  /// 日付範囲で読書記録を取得（start 以上 end 未満）
  Future<List<ReadingLog>> getLogsByDateRange(
    DateTime start,
    DateTime end,
  ) async {
    final maps = await _dbHelper.queryReadingLogsByDateRange(
      ReadingLog.normalizeDate(start).millisecondsSinceEpoch,
      ReadingLog.normalizeDate(end).millisecondsSinceEpoch,
    );
    return maps.map((map) => ReadingLog.fromMap(map)).toList();
  }

  /// 読書記録を削除
  Future<void> deleteLog(int id) async {
    await _dbHelper.deleteReadingLog(id);
  }

  /// 連続読書日数を計算
  Future<int> getStreakDays({DateTime? today}) async {
    final dates = await _dbHelper.queryDistinctReadingLogDates();
    return calculateStreak(
      dates.map(DateTime.fromMillisecondsSinceEpoch),
      today: today ?? DateTime.now(),
    );
  }
}
