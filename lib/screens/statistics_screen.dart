import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/statistics_provider.dart';
import 'package:book_manager/utils/breakpoints.dart';
import 'package:book_manager/utils/currency_formatter.dart';
import 'package:book_manager/utils/reading_statistics.dart';
import 'package:book_manager/utils/reading_status_color.dart';
import 'package:book_manager/utils/stacked_height.dart';
import 'package:book_manager/utils/tsundoku_stats.dart';
import 'package:book_manager/widgets/readable_width.dart';
import 'package:book_manager/widgets/reading_activity_card.dart';
import 'package:book_manager/widgets/reading_books_row.dart';
import 'package:book_manager/widgets/reading_goal_card.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 読書統計画面
class StatisticsScreen extends ConsumerWidget {
  const StatisticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final booksAsync = ref.watch(booksProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.navStatistics),
        centerTitle: true,
      ),
      body: booksAsync.when(
        data: (books) {
          if (books.isEmpty) {
            return _buildEmptyState(context);
          }
          return _buildStatistics(context, books);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                size: 48,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                AppStrings.errorOccurred,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                error.toString(),
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.bar_chart,
            size: 80,
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          const SizedBox(height: 16),
          Text(
            AppStrings.statisticsEmpty,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatistics(BuildContext context, List<Book> books) {
    final total = books.length;
    final statusCounts = {
      for (final status in ReadingStatus.values)
        status: books.where((b) => b.status == status).length,
    };

    final cards = <Widget>[
      // 読書目標カード
      const ReadingGoalCard(),

      // サマリーカード
      Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Text(
                AppStrings.totalBooks,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                AppStrings.bookCount(total),
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),

      // ステータス別内訳カード
      Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.statusBreakdown,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              _StatusPieChart(counts: statusCounts, total: total),
              const SizedBox(height: 16),
              for (final status in ReadingStatus.values) ...[
                _StatusLegendRow(
                  status: status,
                  count: statusCounts[status]!,
                  total: total,
                ),
                if (status == ReadingStatus.reading &&
                    statusCounts[status]! > 0) ...[
                  const SizedBox(height: 8),
                  Padding(
                    // 凡例のステータス名と左をそろえる
                    padding: const EdgeInsets.only(
                      left: _StatusLegendRow.labelIndent,
                    ),
                    child: ReadingBooksRow(books: books),
                  ),
                ],
                if (status != ReadingStatus.values.last)
                  const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ),

      // 積読のまとめカード
      const _TsundokuCard(),

      // 読了冊数の推移カード
      const _CompletionChartCard(),

      // 積み上げた高さカード
      _StackedHeightCard(
        summary: StackedHeightSummary.of(books, now: DateTime.now()),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // 広いときは、1年分のタイルを横いっぱいに出し、その下を左右2列に分ける
        // （左: 目標・冊数・内訳・高さ / 右: 積読・読了の推移）
        if (constraints.maxWidth >= Breakpoints.twoPane) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: _CardColumn([
              const ReadingActivityCard(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _CardColumn([
                      cards[0],
                      cards[1],
                      cards[2],
                      cards[5],
                    ]),
                  ),
                  const SizedBox(width: 16),
                  Expanded(child: _CardColumn([cards[3], cards[4]])),
                ],
              ),
            ]),
          );
        }
        return ReadableWidth(
          builder: (context, margin) => SingleChildScrollView(
            padding: margin + const EdgeInsets.all(16),
            child: _CardColumn([
              cards.first,
              const ReadingActivityCard(),
              ...cards.skip(1),
            ]),
          ),
        );
      },
    );
  }
}

/// カードを間を空けて縦に並べる
class _CardColumn extends StatelessWidget {
  const _CardColumn(this.cards);

  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: cards,
    );
  }
}

/// 積読の冊数・金額・期間
class _TsundokuCard extends ConsumerWidget {
  const _TsundokuCard();

  static String periodLabel(TsundokuPeriod period) => switch (period) {
    TsundokuPeriod.underOneMonth => AppStrings.tsundokuUnderOneMonth,
    TsundokuPeriod.underSixMonths => AppStrings.tsundokuUnderSixMonths,
    TsundokuPeriod.underOneYear => AppStrings.tsundokuUnderOneYear,
    TsundokuPeriod.oneYearOrMore => AppStrings.tsundokuOneYearOrMore,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final secondaryStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final statsAsync = ref.watch(tsundokuStatsProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.tsundokuStatsTitle,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            ...statsAsync.when(
              data: (stats) => _content(context, stats, secondaryStyle),
              loading: () => const [Center(child: CircularProgressIndicator())],
              error: (error, stackTrace) => [
                Text(AppStrings.tsundokuStatsLoadError, style: secondaryStyle),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    TsundokuStats stats,
    TextStyle? secondaryStyle,
  ) {
    final theme = Theme.of(context);
    final valueStyle = theme.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.bold,
    );
    final thisMonth = [
      const Divider(height: 32),
      Text(AppStrings.tsundokuThisMonth, style: theme.textTheme.bodyLarge),
      const SizedBox(height: 4),
      Text(
        '${AppStrings.tsundokuAddedThisMonth(stats.addedThisMonth)}　'
        '${AppStrings.tsundokuStartedThisMonth(stats.startedThisMonth)}',
        style: theme.textTheme.bodyMedium,
      ),
    ];
    if (stats.count == 0) {
      return [
        Text(AppStrings.tsundokuNone, style: secondaryStyle),
        ...thisMonth,
      ];
    }
    final longest = stats.longest!;
    return [
      Row(
        children: [
          Expanded(
            child: _LabeledValue(
              label: AppStrings.tsundokuCountLabel,
              value: AppStrings.bookCount(stats.count),
              valueStyle: valueStyle,
            ),
          ),
          Expanded(
            child: _LabeledValue(
              label: AppStrings.tsundokuAmountLabel,
              value: formatYen(stats.totalAmount),
              valueStyle: valueStyle,
            ),
          ),
        ],
      ),
      if (stats.unpricedCount > 0) ...[
        const SizedBox(height: 4),
        Text(
          AppStrings.unpricedBooksNote(stats.unpricedCount),
          style: secondaryStyle,
        ),
      ],
      const SizedBox(height: 16),
      _LabeledValue(
        label: AppStrings.tsundokuLongest,
        value: AppStrings.tsundokuLongestValue(
          longest.book.title,
          longest.days,
        ),
        valueStyle: theme.textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 12),
      _LabeledValue(
        label: AppStrings.tsundokuAverage,
        value: AppStrings.dayCount(stats.averageDays!.round()),
        valueStyle: theme.textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 16),
      Text(AppStrings.tsundokuPeriods, style: theme.textTheme.bodyLarge),
      const SizedBox(height: 8),
      for (final period in TsundokuPeriod.values) ...[
        _TsundokuPeriodRow(
          label: periodLabel(period),
          count: stats.periodCounts[period]!,
          total: stats.count,
          color: ReadingStatus.tsundoku.color,
        ),
        const SizedBox(height: 8),
      ],
      ...thisMonth,
      const SizedBox(height: 12),
      Text(AppStrings.priceSourceNote, style: secondaryStyle),
      Text(AppStrings.tsundokuSinceNote, style: secondaryStyle),
    ];
  }
}

/// 小さい見出しと値
class _LabeledValue extends StatelessWidget {
  const _LabeledValue({
    required this.label,
    required this.value,
    required this.valueStyle,
  });

  final String label;
  final String value;
  final TextStyle? valueStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(value, style: valueStyle),
      ],
    );
  }
}

/// 読んだ本・積読の本を積み上げた高さ
class _StackedHeightCard extends StatelessWidget {
  const _StackedHeightCard({required this.summary});

  final StackedHeightSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.stackedHeightTitle,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            if (summary.isEmpty)
              Text(
                AppStrings.stackedHeightEmpty,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            else ...[
              _CompletedHeight(height: summary.completed),
              const Divider(height: 32),
              _HeightRow(
                label: AppStrings.stackedHeightTsundoku,
                height: summary.tsundoku,
              ),
              const SizedBox(height: 12),
              _HeightRow(
                label: AppStrings.stackedHeightThisYear,
                height: summary.completedThisYear,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 読んだ本の高さ（大きな数字と、身近なものとのくらべ）
class _CompletedHeight extends StatelessWidget {
  const _CompletedHeight({required this.height});

  final StackedHeight height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final millimeters = height.millimeters;
    final reached = HeightLandmark.reachedBy(millimeters);
    final next = HeightLandmark.nextAbove(millimeters);
    final secondaryStyle = theme.textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _BookStack(count: height.countedBooks),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.stackedHeightCompleted,
                    style: theme.textTheme.bodyMedium,
                  ),
                  Text(
                    formatHeight(millimeters),
                    style: theme.textTheme.headlineLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.primary,
                    ),
                  ),
                  Text(
                    AppStrings.stackedHeightBooks(
                      height.countedBooks,
                      formatThousands(height.totalPages),
                    ),
                    style: secondaryStyle,
                  ),
                ],
              ),
            ),
          ],
        ),
        if (reached != null) ...[
          const SizedBox(height: 12),
          Text(
            AppStrings.landmarkTimes(
              reached.label,
              formatTimes(millimeters / reached.millimeters),
            ),
            style: theme.textTheme.bodyMedium,
          ),
        ],
        const SizedBox(height: 4),
        Text(
          next != null
              ? AppStrings.landmarkNextGoal(
                  formatHeight(next.millimeters - millimeters),
                  next.label,
                )
              : AppStrings.landmarkAllReached(HeightLandmark.values.last.label),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.tertiary,
          ),
        ),
        if (height.missingPagesBooks > 0) ...[
          const SizedBox(height: 4),
          Text(
            AppStrings.stackedHeightMissingNote(height.missingPagesBooks),
            style: secondaryStyle,
          ),
        ],
      ],
    );
  }
}

/// 積読の山・今年の分の1行
class _HeightRow extends StatelessWidget {
  const _HeightRow({required this.label, required this.height});

  final String label;
  final StackedHeight height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondaryStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.bodyLarge),
              Text(
                AppStrings.stackedHeightBooks(
                  height.countedBooks,
                  formatThousands(height.totalPages),
                ),
                style: secondaryStyle,
              ),
              if (height.missingPagesBooks > 0)
                Text(
                  AppStrings.stackedHeightMissingNote(height.missingPagesBooks),
                  style: secondaryStyle,
                ),
            ],
          ),
        ),
        Text(
          formatHeight(height.millimeters),
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

/// 本の背を積み重ねた絵（飾り。最大8冊分）
class _BookStack extends StatelessWidget {
  const _BookStack({required this.count});

  final int count;

  static const _maxBooks = 8;
  static const _widths = [64.0, 56.0, 68.0, 52.0, 60.0, 66.0, 54.0, 62.0];
  static const _offsets = [0.0, 6.0, -3.0, 8.0, 2.0, -4.0, 5.0, 0.0];

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final colors = [
      colorScheme.primary,
      colorScheme.tertiary,
      colorScheme.secondary,
      colorScheme.primaryContainer,
      colorScheme.tertiaryContainer,
    ];
    final books = count.clamp(1, _maxBooks);

    return ExcludeSemantics(
      child: SizedBox(
        width: 84,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 下から積むので、上の本から順に並べる
            for (var i = books - 1; i >= 0; i--)
              Transform.translate(
                offset: Offset(_offsets[i], 0),
                child: Container(
                  width: _widths[i],
                  height: 12,
                  margin: const EdgeInsets.only(top: 2),
                  decoration: BoxDecoration(
                    color: colors[i % colors.length],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 円グラフの凡例の1行（色の丸・ステータス名・冊数・割合）
class _StatusLegendRow extends StatelessWidget {
  const _StatusLegendRow({
    required this.status,
    required this.count,
    required this.total,
  });

  final ReadingStatus status;
  final int count;
  final int total;

  static const _dotSize = 12.0;
  static const _dotGap = 12.0;

  /// ステータス名の左端までの幅
  static const labelIndent = _dotSize + _dotGap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // 四捨五入するので、合計が 100% にならないことがある
    final percent = total > 0 ? (count / total * 100).round() : 0;

    return MergeSemantics(
      child: Row(
        children: [
          Container(
            width: _dotSize,
            height: _dotSize,
            decoration: BoxDecoration(
              color: status.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: _dotGap),
          Expanded(
            // 文字を大きくする設定で1行に入りきらないときは、数字を次の行に送る
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(status.displayName, style: theme.textTheme.bodyLarge),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      AppStrings.bookCount(count),
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    // 割合の右端と、冊数の右端を各行でそろえる
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 56),
                      child: Text(
                        AppStrings.statusRatio(percent),
                        textAlign: TextAlign.end,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 積読の期間ごとの冊数（全体に対する割合の横棒付き）
class _TsundokuPeriodRow extends StatelessWidget {
  const _TsundokuPeriodRow({
    required this.label,
    required this.count,
    required this.total,
    required this.color,
  });

  final String label;
  final int count;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ratio = total > 0 ? count / total : 0.0;

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(color: color, fontWeight: FontWeight.bold),
            ),
            Text(
              AppStrings.bookCount(count),
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: ratio,
          backgroundColor: color.withValues(alpha: 0.15),
          valueColor: AlwaysStoppedAnimation<Color>(color),
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
        ),
      ],
    );
  }
}

/// ステータス別内訳の円グラフ（中央に合計冊数を表示）
class _StatusPieChart extends StatelessWidget {
  const _StatusPieChart({required this.counts, required this.total});

  final Map<ReadingStatus, int> counts;
  final int total;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 160,
      child: Stack(
        alignment: Alignment.center,
        children: [
          PieChart(
            PieChartData(
              centerSpaceRadius: 48,
              sectionsSpace: 2,
              startDegreeOffset: -90,
              sections: [
                for (final status in ReadingStatus.values)
                  if (counts[status]! > 0)
                    PieChartSectionData(
                      value: counts[status]!.toDouble(),
                      color: status.color,
                      radius: 28,
                      showTitle: false,
                    ),
              ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$total',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(
                AppStrings.bookUnit,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 読了冊数グラフの集計単位
enum _ChartPeriod {
  monthly, // 月別
  yearly, // 年別
}

/// 読了冊数の推移（月別・年別の棒グラフ）
class _CompletionChartCard extends HookConsumerWidget {
  const _CompletionChartCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = useState(_ChartPeriod.monthly);
    final datesAsync = ref.watch(completionDatesProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.completionTrend,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            SegmentedButton<_ChartPeriod>(
              segments: const [
                ButtonSegment(
                  value: _ChartPeriod.monthly,
                  label: Text(AppStrings.monthly),
                ),
                ButtonSegment(
                  value: _ChartPeriod.yearly,
                  label: Text(AppStrings.yearly),
                ),
              ],
              selected: {period.value},
              onSelectionChanged: (selection) => period.value = selection.first,
            ),
            const SizedBox(height: 16),
            datesAsync.when(
              data: (dates) {
                final now = DateTime.now();
                final counts = period.value == _ChartPeriod.monthly
                    ? countMonthlyCompletions(dates, now: now)
                    : countYearlyCompletions(dates, now: now);
                return _CompletionBarChart(
                  counts: counts,
                  period: period.value,
                );
              },
              loading: () => const SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.completionLoadError,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: Theme.of(context).colorScheme.error),
                  ),
                  TextButton(
                    onPressed: () => ref.invalidate(completionDatesProvider),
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

class _CompletionBarChart extends StatelessWidget {
  const _CompletionBarChart({required this.counts, required this.period});

  final List<CompletionCount> counts;
  final _ChartPeriod period;

  String _axisLabel(DateTime date) {
    return period == _ChartPeriod.monthly
        ? AppStrings.monthLabel(date.month)
        : '${date.year}';
  }

  String _tooltipLabel(DateTime date) {
    return period == _ChartPeriod.monthly
        ? AppStrings.yearMonth(date)
        : AppStrings.yearLabel(date.year);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final labelStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
      fontSize: 10,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );

    final total = counts.fold(0, (sum, c) => sum + c.count);
    final maxCount = counts.fold(0, (m, c) => c.count > m ? c.count : m);
    // 目盛りは整数で4分割。最大値の上に少し余白を残し、上端を目盛りに揃える
    final interval = ((maxCount + 1) / 4).ceilToDouble();
    final maxY = interval * 4;

    final summary = period == _ChartPeriod.monthly
        ? AppStrings.recentMonthsSummary(counts.length, total)
        : AppStrings.yearRangeSummary(
            counts.first.period.year,
            counts.last.period.year,
            total,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(summary, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 16),
        SizedBox(
          height: 200,
          child: BarChart(
            BarChartData(
              maxY: maxY,
              alignment: BarChartAlignment.spaceAround,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: interval,
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    interval: interval,
                    getTitlesWidget: (value, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text('${value.toInt()}', style: labelStyle),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    getTitlesWidget: (value, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text(
                        _axisLabel(counts[value.toInt()].period),
                        style: labelStyle,
                      ),
                    ),
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => colorScheme.inverseSurface,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                      BarTooltipItem(
                        '${_tooltipLabel(counts[groupIndex].period)}\n'
                        '${AppStrings.bookCount(rod.toY.toInt())}',
                        TextStyle(color: colorScheme.onInverseSurface),
                      ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < counts.length; i++)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: counts[i].count.toDouble(),
                        color: colorScheme.primary,
                        width: period == _ChartPeriod.monthly ? 12 : 20,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
