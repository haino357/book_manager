import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_log.dart';
import 'package:flutter/foundation.dart';

/// 本の更新で読書カレンダーに付ける・消す自動の記録の日と、読んだページ数の増減
class AutoReadingLogChanges {
  const AutoReadingLogChanges({
    this.add = const {},
    this.remove = const {},
    this.removeIfNoPages = const {},
    this.pages = const {},
    this.movePages,
  });

  /// 自動で記録を付ける日（時刻は 00:00:00）
  final Set<DateTime> add;

  /// 自動で付けた記録を消す日（時刻は 00:00:00。手で付けた記録は消さない）
  final Set<DateTime> remove;

  /// 読んだページ数が入っていなければ、自動で付けた記録を消す日
  final Set<DateTime> removeIfNoPages;

  /// その日の記録に足すページ数（負なら引く）
  final Map<DateTime, int> pages;

  /// 自動の記録を消す日（[remove] に入っている）のページ数を、別の日に移す
  final ({DateTime from, DateTime to})? movePages;

  bool get isEmpty =>
      add.isEmpty && remove.isEmpty && removeIfNoPages.isEmpty && pages.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is AutoReadingLogChanges &&
      setEquals(other.add, add) &&
      setEquals(other.remove, remove) &&
      setEquals(other.removeIfNoPages, removeIfNoPages) &&
      mapEquals(other.pages, pages) &&
      other.movePages == movePages;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(add),
    Object.hashAllUnordered(remove),
    Object.hashAllUnordered(removeIfNoPages),
    Object.hashAllUnordered(pages.entries.map((e) => (e.key, e.value))),
    movePages,
  );

  @override
  String toString() =>
      'AutoReadingLogChanges(add: $add, remove: $remove, '
      'removeIfNoPages: $removeIfNoPages, pages: $pages, '
      'movePages: $movePages)';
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
///
/// 読んだページ数も、記録を付ける日ごとに決める（[_readPages]）。
/// - 読了日を変えたら、前の日のページ数を新しい日に移す
/// - 読書開始日を変えても、読んだページ数が入っている日の記録は消さない
AutoReadingLogChanges autoReadingLogChanges(
  Book before,
  Book after, {
  required DateTime today,
  bool isReRead = false,
}) {
  final add = <DateTime>{};
  final remove = <DateTime>{};
  final removeIfNoPages = <DateTime>{};
  ({DateTime from, DateTime to})? movePages;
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
      // 前の読書開始日に本当に読んでいれば（ページ数があれば）、記録を残す
      removeIfNoPages.add(day(before.startedAt!));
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
      movePages = (from: day(before.completedAt!), to: completed);
    }
  } else if (wasCompleted && !isReRead && before.completedAt != null) {
    remove.add(day(before.completedAt!));
  }

  // 付ける日の記録は消さない（例: 読了日を今日に変えた日に、ページも増やした）
  remove.removeAll(add);
  removeIfNoPages.removeAll(add);

  final read = isReRead ? null : _readPages(before, after, today: day(today));
  return AutoReadingLogChanges(
    add: add,
    remove: remove,
    removeIfNoPages: removeIfNoPages,
    // 増えた分は、記録を付ける日にだけ足す
    pages: read != null && (read.pages < 0 || add.contains(read.date))
        ? {read.date: read.pages}
        : const {},
    movePages: movePages,
  );
}

/// 読んだページの変化から、どの日に何ページ読んだかを決める（変わらなければ null）
///
/// - 読書中 → [today]。ページを減らしたときは、入力の直しとして負の数にする
/// - 読了にした → 読了日。最後のページまで進んだ分
///
/// 読んだページが空だった本に初めて入れたページは、その日に読み始めた本だけ数える。
/// 前から読んでいた本では、いつ読んだ分か分からないため（途中まで読んだ本に
/// 「150」と入れて、1日で150ページ読んだことにしない）。
({DateTime date, int pages})? _readPages(
  Book before,
  Book after, {
  required DateTime today,
}) {
  final isCompleting =
      after.status == ReadingStatus.completed &&
      before.status != ReadingStatus.completed;
  if (after.status != ReadingStatus.reading && !isCompleting) {
    return null;
  }
  final date = isCompleting
      ? ReadingLog.normalizeDate(after.completedAt ?? today)
      : today;
  final startedAt = after.startedAt;
  final startedOnDate =
      startedAt == null || ReadingLog.normalizeDate(startedAt) == date;
  final beforePage = before.currentPage ?? (startedOnDate ? 0 : null);
  final afterPage = after.currentPage ?? (startedOnDate ? 0 : null);
  if (beforePage == null || afterPage == null) {
    return null;
  }
  final pages = afterPage - beforePage;
  if (pages == 0 || (isCompleting && pages < 0)) {
    return null;
  }
  return (date: date, pages: pages);
}
