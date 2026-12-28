import 'dart:math';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/main_navigation_provider.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/utils/currency_formatter.dart';
import 'package:book_manager/utils/reading_activity.dart';
import 'package:book_manager/utils/reading_activity_color.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 読書アクティビティ（直近1年に読んだページ数を、日ごとの緑のタイルで出す）
class ReadingActivityCard extends HookConsumerWidget {
  const ReadingActivityCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activityAsync = ref.watch(readingActivityProvider);
    final selectedDay = useState<DateTime?>(null);
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.readingActivity,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            activityAsync.when(
              data: (activity) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    AppStrings.readingActivitySummary(
                      activity.readingDays,
                      activity.totalPages > 0
                          ? formatThousands(activity.totalPages)
                          : null,
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  // 365日を1つずつ読み上げず、上のまとめだけを読む
                  ExcludeSemantics(
                    child: _ActivityGrid(
                      activity: activity,
                      selectedDay: selectedDay.value,
                      onDaySelected: (day) => selectedDay.value = day,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const ExcludeSemantics(child: _ActivityLegend()),
                  const SizedBox(height: 8),
                  _SelectedDayRow(activity: activity, day: selectedDay.value),
                ],
              ),
              loading: () => const SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.logLoadError,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                  TextButton(
                    onPressed: () => ref.invalidate(readingActivityProvider),
                    child: const Text(AppStrings.retry),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 週ごとの列に並べたタイル（左の曜日は固定し、右は狭いと横にスクロールする）
class _ActivityGrid extends StatelessWidget {
  const _ActivityGrid({
    required this.activity,
    required this.selectedDay,
    required this.onDaySelected,
  });

  /// スクロールするときの、タイル1つ分の幅（間を含む）
  static const _scrollPitch = 19.0;

  /// 1年分を収めるときの、タイル1つ分の幅の下限（これより狭くなるならスクロールする）
  static const _minFitPitch = 13.0;
  static const _maxFitPitch = 22.0;
  static const _weekdayWidth = 20.0;

  final ReadingActivity activity;
  final DateTime? selectedDay;
  final ValueChanged<DateTime> onDaySelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final monthHeight = MediaQuery.textScalerOf(context).scale(18);

    return LayoutBuilder(
      builder: (context, constraints) {
        final fitPitch =
            (constraints.maxWidth - _weekdayWidth) / ReadingActivity.weekCount;
        final fits = fitPitch >= _minFitPitch;
        final pitch = fits ? min(fitPitch, _maxFitPitch) : _scrollPitch;
        final width = pitch * ReadingActivity.weekCount;

        final tiles = SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: width,
                height: monthHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final (:week, :month) in activity.monthLabels)
                      // 右の端では、文字がはみ出すので出さない
                      if (week < ReadingActivity.weekCount - 1)
                        Positioned(
                          left: week * pitch,
                          child: Text(
                            AppStrings.monthLabel(month),
                            style: labelStyle,
                          ),
                        ),
                  ],
                ),
              ),
              GestureDetector(
                onTapUp: (details) {
                  final day = activity.dayAt(
                    details.localPosition.dx ~/ pitch,
                    details.localPosition.dy ~/ pitch,
                  );
                  if (day != null) {
                    onDaySelected(day);
                  }
                },
                child: CustomPaint(
                  key: const ValueKey('reading_activity_tiles'),
                  size: Size(width, pitch * 7),
                  painter: _TilesPainter(
                    activity: activity,
                    selectedDay: selectedDay,
                    pitch: pitch,
                    scheme: theme.colorScheme,
                  ),
                ),
              ),
            ],
          ),
        );

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(top: monthHeight),
              child: Column(
                children: [
                  for (final (index, label) in AppStrings.weekdayLabels.indexed)
                    SizedBox(
                      width: _weekdayWidth,
                      height: pitch,
                      // 1行おき（月・水・金・日）に出す
                      child: index.isEven
                          ? FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(label, style: labelStyle),
                            )
                          : null,
                    ),
                ],
              ),
            ),
            Expanded(
              child: fits
                  ? Align(alignment: Alignment.topLeft, child: tiles)
                  : SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      // 初めは今週（右の端）を見せる
                      reverse: true,
                      child: tiles,
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _TilesPainter extends CustomPainter {
  const _TilesPainter({
    required this.activity,
    required this.selectedDay,
    required this.pitch,
    required this.scheme,
  });

  final ReadingActivity activity;
  final DateTime? selectedDay;
  final double pitch;
  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    final gap = pitch >= 16 ? 3.0 : 2.0;
    final tile = pitch - gap;
    final radius = Radius.circular(tile / 5);
    for (var week = 0; week < ReadingActivity.weekCount; week++) {
      for (var weekday = 0; weekday < 7; weekday++) {
        final day = activity.dayAt(week, weekday);
        if (day == null) {
          continue;
        }
        final rect = Rect.fromLTWH(
          week * pitch + gap / 2,
          weekday * pitch + gap / 2,
          tile,
          tile,
        );
        final shape = RRect.fromRectAndRadius(rect, radius);
        final fill = Paint()..color = activity.levelOn(day).color(scheme);
        if (day != selectedDay) {
          canvas.drawRRect(shape, fill);
          continue;
        }
        // 選んだ日は、どの濃さでも見分けられるよう、枠と色の間を背景の色で空ける
        canvas
          ..drawRRect(shape, Paint()..color = scheme.onSurface)
          ..drawRRect(
            shape.deflate(1.5),
            Paint()..color = scheme.surfaceContainerLow,
          )
          ..drawRRect(shape.deflate(3), fill);
      }
    }
  }

  @override
  bool shouldRepaint(_TilesPainter oldDelegate) =>
      oldDelegate.activity != activity ||
      oldDelegate.selectedDay != selectedDay ||
      oldDelegate.pitch != pitch ||
      oldDelegate.scheme != scheme;
}

/// 濃さの凡例（少ない → 多い）と、区切りのページ数
class _ActivityLegend extends StatelessWidget {
  const _ActivityLegend();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        for (final level in ReadingActivityLevel.values)
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: level.color(theme.colorScheme),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Text(switch (level) {
                ReadingActivityLevel.none => AppStrings.readingActivityNone,
                ReadingActivityLevel.lowest => AppStrings.readingActivityUnder(
                  ReadingActivityLevel.low.minPages,
                ),
                _ => AppStrings.readingActivityFrom(level.minPages),
              }, style: style),
            ],
          ),
      ],
    );
  }
}

/// 押したタイルの日付とページ数。カレンダーのその日へ移るボタンを付ける
class _SelectedDayRow extends ConsumerWidget {
  const _SelectedDayRow({required this.activity, required this.day});

  final ReadingActivity activity;
  final DateTime? day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final day = this.day;
    if (day == null) {
      return ExcludeSemantics(
        child: ConstrainedBox(
          // 日を選んだときに、下のカードが動かないようにする
          constraints: const BoxConstraints(minHeight: 48),
          child: Align(
            alignment: Alignment.centerLeft,
            heightFactor: 1,
            child: Text(
              AppStrings.readingActivityHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }

    final pages = activity.pagesOn(day);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  AppStrings.readingActivityDay(day),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  !activity.hasLog(day)
                      ? AppStrings.readingActivityNone
                      : pages == null || pages == 0
                      ? AppStrings.readingActivityNoPages
                      : AppStrings.readingActivityPages(formatThousands(pages)),
                  style: theme.textTheme.titleSmall,
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => showCalendarDay(ref, day),
            child: const Text(AppStrings.readingActivityOpenCalendar),
          ),
        ],
      ),
    );
  }
}
