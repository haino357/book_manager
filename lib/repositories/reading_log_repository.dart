import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/utils/reading_streak.dart';

/// 読書記録のリポジトリ（データアクセス層）
class ReadingLogRepository {
  ReadingLogRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper();
  final DatabaseHelper _dbHelper;

  /// 読書記録を追加
  ///
  /// 同じ日・同じ本（本の指定なしを含む）の記録がすでにあれば
  /// [DuplicateReadingLogException] を投げる。
  Future<ReadingLog> addLog({required DateTime date, String? bookId}) async {
    final normalizedDate = ReadingLog.normalizeDate(date);
    final now = DateTime.now();
    final id = await _dbHelper.insertReadingLogIfAbsent({
      'date': normalizedDate.millisecondsSinceEpoch,
      'book_id': bookId,
      'created_at': now.millisecondsSinceEpoch,
    });
    if (id == null) {
      throw DuplicateReadingLogException(date: normalizedDate, bookId: bookId);
    }
    if (bookId != null) {
      await _dbHelper.touchBook(bookId, now);
    }
    return ReadingLog(
      id: id,
      date: normalizedDate,
      bookId: bookId,
      createdAt: now,
    );
  }

  /// 本の更新から自動で読書記録を付ける
  ///
  /// 同じ日・同じ本の記録（手で付けたものを含む）がすでにあれば付けずに null を返す。
  /// [pages] はその日に読んだページ数。すでに記録があるときは、その記録に足す。
  Future<ReadingLog?> addAutoLog({
    required DateTime date,
    required String bookId,
    int? pages,
  }) async {
    final normalizedDate = ReadingLog.normalizeDate(date);
    final now = DateTime.now();
    final id = await _dbHelper.insertReadingLogIfAbsent({
      'date': normalizedDate.millisecondsSinceEpoch,
      'book_id': bookId,
      'created_at': now.millisecondsSinceEpoch,
      'source': ReadingLogSource.auto.value,
      'pages': pages,
    });
    if (id == null) {
      if (pages != null) {
        await addPages(date: date, bookId: bookId, pages: pages);
      }
      return null;
    }
    await _dbHelper.touchBook(bookId, now);
    return ReadingLog(
      id: id,
      date: normalizedDate,
      bookId: bookId,
      createdAt: now,
      source: ReadingLogSource.auto,
      pages: pages,
    );
  }

  /// その日・その本の記録のページ数に [pages] を足す（負なら引く。0 より小さくしない）
  ///
  /// 記録が無い日には何もしない。
  Future<void> addPages({
    required DateTime date,
    required String bookId,
    required int pages,
  }) async {
    await _dbHelper.addReadingLogPages(
      bookId,
      ReadingLog.normalizeDate(date).millisecondsSinceEpoch,
      pages,
    );
  }

  /// その日・その本の自動の読書記録に入っているページ数（無ければ 0）
  Future<int> getAutoLogPages({
    required DateTime date,
    required String bookId,
  }) async {
    return await _dbHelper.queryAutoReadingLogPages(
      bookId,
      ReadingLog.normalizeDate(date).millisecondsSinceEpoch,
    );
  }

  /// 本の自動の読書記録のうち、[dates] の日のものを消す（手で付けた記録は残す）
  ///
  /// [keepWithPages] なら、読んだページ数が入っている記録も残す。
  Future<int> deleteAutoLogs({
    required String bookId,
    required Iterable<DateTime> dates,
    bool keepWithPages = false,
  }) async {
    return await _dbHelper.deleteAutoReadingLogs(bookId, [
      for (final date in dates)
        ReadingLog.normalizeDate(date).millisecondsSinceEpoch,
    ], keepWithPages: keepWithPages);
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

  /// 読書を記録した日（重複なし）
  Future<List<DateTime>> getReadDates() async {
    final dates = await _dbHelper.queryDistinctReadingLogDates();
    return dates.map(DateTime.fromMillisecondsSinceEpoch).toList();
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

/// 同じ日・同じ本の読書記録がすでにある
class DuplicateReadingLogException implements Exception {
  const DuplicateReadingLogException({required this.date, this.bookId});

  final DateTime date;

  /// 本の ID（null は本の指定なし）
  final String? bookId;

  @override
  String toString() => 'DuplicateReadingLogException($date, $bookId)';
}
