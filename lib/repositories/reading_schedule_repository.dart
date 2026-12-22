import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/reading_schedule.dart';

/// 読書の予定のリポジトリ（データアクセス層）
class ReadingScheduleRepository {
  ReadingScheduleRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper();

  final DatabaseHelper _dbHelper;

  /// 全ての予定を、時刻の早い順に取得
  Future<List<ReadingSchedule>> getAll() async {
    final maps = await _dbHelper.queryAllReadingSchedules();
    return maps.map(ReadingSchedule.fromMap).toList();
  }

  /// 予定を追加
  Future<ReadingSchedule> add(ReadingSchedule schedule) async {
    final map = schedule.toMap()..remove('id'); // AUTOINCREMENTのため除外
    final id = await _dbHelper.insertReadingSchedule(map);
    return schedule.copyWith(id: id);
  }

  /// 予定を更新
  Future<void> update(ReadingSchedule schedule) async {
    await _dbHelper.updateReadingSchedule(schedule.id, schedule.toMap());
  }

  /// オン・オフだけを変える
  Future<void> setEnabled(int id, {required bool enabled}) async {
    await _dbHelper.updateReadingSchedule(id, {'is_enabled': enabled ? 1 : 0});
  }

  /// 予定を削除
  Future<void> delete(int id) async {
    await _dbHelper.deleteReadingSchedule(id);
  }
}
