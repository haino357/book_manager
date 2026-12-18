import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_log.dart';

/// 本の更新で読書カレンダーに付ける・消す自動の記録の日
class AutoReadingLogChanges {
  const AutoReadingLogChanges({this.add = const {}, this.remove = const {}});

  /// 自動で記録を付ける日（時刻は 00:00:00）
  final Set<DateTime> add;

  /// 自動で付けた記録を消す日（時刻は 00:00:00。手で付けた記録は消さない）
  final Set<DateTime> remove;

  bool get isEmpty => add.isEmpty && remove.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is AutoReadingLogChanges &&
      _setEquals(other.add, add) &&
      _setEquals(other.remove, remove);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(add),
    Object.hashAllUnordered(remove),
  );

  @override
  String toString() => 'AutoReadingLogChanges(add: $add, remove: $remove)';
}

/// 更新前と更新後の本をくらべて、読書カレンダーに自動で付ける・消す日を決める
///
/// 読んだことがはっきり分かる操作だけを記録する。
/// - 読書中のまま読んだページを増やした → [today]
/// - 読書中にした（もう一度読むを含む） → 読書開始日（無ければ [today]）
/// - 読了にした → 読了日（無ければ [today]）
/// - 読書中・読了のまま読書開始日・読了日を変えた → 変えた後の日。変える前の日の自動の記録は消す
/// - 読了・読書中から戻した → 戻す前の読了日・読書開始日の自動の記録を消す
///   （[isReRead] のときは、前回の読了は本当に読んだ記録なので消さない）
///
/// ページを減らした・未購入や積読にした・ほかの項目を変えたときは付けない。
AutoReadingLogChanges autoReadingLogChanges(
  Book before,
  Book after, {
  required DateTime today,
  bool isReRead = false,
}) {
  final add = <DateTime>{};
  final remove = <DateTime>{};
  DateTime day(DateTime date) => ReadingLog.normalizeDate(date);

  final wasReading = before.status == ReadingStatus.reading;
  final isReading = after.status == ReadingStatus.reading;
  final wasCompleted = before.status == ReadingStatus.completed;
  final isCompleted = after.status == ReadingStatus.completed;

  // 読書中のまま読んだページを増やした（減らしたのは入力の直しとみなす）。
  // 読了にしたときは読んだページが最後まで進むが、記録は読了日に付ける
  final beforePage = before.currentPage ?? 0;
  final afterPage = after.currentPage;
  if (wasReading &&
      isReading &&
      !isReRead &&
      afterPage != null &&
      afterPage > beforePage) {
    add.add(day(today));
  }

  // 読書中にした / 読書中のまま読書開始日を変えた / 読書中から戻した
  if (isReading) {
    final started = day(after.startedAt ?? today);
    if (!wasReading || isReRead) {
      add.add(started);
    } else if (before.startedAt != null && day(before.startedAt!) != started) {
      add.add(started);
      remove.add(day(before.startedAt!));
    }
  } else if (wasReading && !isCompleted && before.startedAt != null) {
    remove.add(day(before.startedAt!));
  }

  // 読了にした / 読了のまま読了日を変えた / 読了から戻した
  if (isCompleted) {
    final completed = day(after.completedAt ?? today);
    if (!wasCompleted) {
      add.add(completed);
    } else if (before.completedAt != null &&
        day(before.completedAt!) != completed) {
      add.add(completed);
      remove.add(day(before.completedAt!));
    }
  } else if (wasCompleted && !isReRead && before.completedAt != null) {
    remove.add(day(before.completedAt!));
  }

  // 付ける日の記録は消さない（例: 読了日を今日に変えた日に、ページも増やした）
  remove.removeAll(add);
  return AutoReadingLogChanges(add: add, remove: remove);
}

bool _setEquals(Set<DateTime> a, Set<DateTime> b) =>
    a.length == b.length && a.containsAll(b);
