import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/utils/app_theme.dart';
import 'package:book_manager/utils/reading_activity.dart';
import 'package:book_manager/utils/reading_activity_color.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

var _id = 0;

ReadingLog _log(DateTime date, {int? pages}) =>
    ReadingLog(id: _id++, date: date, createdAt: date, pages: pages);

void main() {
  final today = DateTime(2026, 12, 28); // 月曜

  group('濃さの段階', () {
    test('20・50・100ページで区切る', () {
      for (final (pages, level) in [
        (null, ReadingActivityLevel.lowest),
        (0, ReadingActivityLevel.lowest),
        (19, ReadingActivityLevel.lowest),
        (20, ReadingActivityLevel.low),
        (49, ReadingActivityLevel.low),
        (50, ReadingActivityLevel.high),
        (99, ReadingActivityLevel.high),
        (100, ReadingActivityLevel.highest),
        (1000, ReadingActivityLevel.highest),
      ]) {
        expect(ReadingActivityLevel.ofPages(pages), level, reason: '$pagesページ');
      }
    });

    test('ライト・ダークとも、5段階が全て違う色で、読むほど背景から離れる', () {
      for (final brightness in Brightness.values) {
        final scheme = buildAppTheme(brightness).colorScheme;
        final colors = [
          for (final level in ReadingActivityLevel.values) level.color(scheme),
        ];
        expect(colors.toSet(), hasLength(5));
        final background = scheme.surfaceContainerLow.computeLuminance();
        final distances = [
          for (final color in colors.skip(1))
            (color.computeLuminance() - background).abs(),
        ];
        expect(distances, [...distances]..sort(), reason: '$brightness');
      }
    });
  });

  group('日ごとのまとめ', () {
    test('同じ日の記録のページ数を足し、ページ数の無い記録だけの日は分からないままにする', () {
      final activity = ReadingActivity.of([
        _log(today, pages: 30),
        _log(today),
        _log(today, pages: 25),
        _log(DateTime(2026, 12, 27)),
      ], today: today);

      expect(activity.pagesOn(today), 55);
      expect(activity.levelOn(today), ReadingActivityLevel.high);
      final yesterday = DateTime(2026, 12, 27);
      expect(activity.hasLog(yesterday), isTrue);
      expect(activity.pagesOn(yesterday), isNull);
      expect(activity.levelOn(yesterday), ReadingActivityLevel.lowest);
      expect(
        activity.levelOn(DateTime(2026, 12, 26)),
        ReadingActivityLevel.none,
      );
      expect(activity.readingDays, 2);
      expect(activity.totalPages, 55);
    });

    test('今日までの365日の外の記録は数えない', () {
      final activity = ReadingActivity.of([
        _log(DateTime(2025, 12, 28), pages: 1),
        _log(DateTime(2025, 12, 29), pages: 2),
        _log(DateTime(2026, 12, 29), pages: 4),
      ], today: DateTime(2026, 12, 28, 23, 59));

      expect(activity.firstDay, DateTime(2025, 12, 29));
      expect(activity.readingDays, 1);
      expect(activity.totalPages, 2);
    });
  });

  group('タイルの並び', () {
    test('月曜始まりで並べ、今日を最後の列に置く。今日より後と1年より前は空ける', () {
      final wednesday = DateTime(2026, 12, 30);
      final activity = ReadingActivity.of(const [], today: wednesday);
      const last = ReadingActivity.weekCount - 1;

      expect(activity.dayAt(last, 0), DateTime(2026, 12, 28));
      expect(activity.dayAt(last, 2), wednesday);
      expect(activity.dayAt(last, 3), isNull);
      // 最初の日（2025-12-31）は水曜
      expect(activity.dayAt(0, 1), isNull);
      expect(activity.dayAt(0, 2), DateTime(2025, 12, 31));
      expect(activity.dayAt(-1, 0), isNull);
      expect(activity.dayAt(0, 7), isNull);
      expect(activity.dayAt(ReadingActivity.weekCount, 0), isNull);
    });

    test('何曜日でも、うるう年をまたいでも、365日が1つずつ並ぶ', () {
      // 2028年はうるう年。2月29日の前後と、1週間の全ての曜日を確かめる
      for (var offset = 0; offset < 7; offset++) {
        final day = DateTime(2028, 2, 26 + offset);
        final activity = ReadingActivity.of(const [], today: day);
        final days = [
          for (var week = 0; week < ReadingActivity.weekCount; week++)
            for (var weekday = 0; weekday < 7; weekday++)
              if (activity.dayAt(week, weekday) case final date?) date,
        ];
        expect(days, hasLength(365), reason: '$day');
        expect(days.toSet(), hasLength(365));
        expect(days.first, activity.firstDay);
        expect(days.last, day);
      }
      final leap = ReadingActivity.of(const [], today: DateTime(2028, 12, 31));
      expect(leap.firstDay, DateTime(2028, 1, 2));
    });

    test('月の見出しは、1日を含む週に12か月分を古い順に出す', () {
      final labels = ReadingActivity.of(const [], today: today).monthLabels;
      expect(
        [for (final label in labels) label.month],
        [for (var month = 1; month <= 12; month++) month],
      );
      // 2026-01-01 は、最初の週（2025-12-29 から）に入る
      expect(labels.first.week, 0);
    });
  });
}
