import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/main_navigation_provider.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/repositories/reading_log_repository.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/utils/breakpoints.dart';
import 'package:book_manager/widgets/book_cover_image.dart';
import 'package:book_manager/widgets/book_picker_sheet.dart';
import 'package:book_manager/widgets/readable_width.dart';
import 'package:book_manager/widgets/reading_calendar.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('ReadingCalendar');

/// 読書カレンダー画面
class ReadingCalendarScreen extends HookConsumerWidget {
  const ReadingCalendarScreen({super.key, this.today});

  /// 今日の日付（テスト用。省略時は現在日時）
  final DateTime? today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // タブとして開いたままになるため、アプリに戻ったときに日付が変わっていれば
    // 今日・表示中の月・選択中の日・連続読書日数を新しい日付に合わせる
    final now = useState(DateTime.now());
    final todayDate = ReadingLog.normalizeDate(today ?? now.value);
    final focusedMonth = useState(monthKey(todayDate));
    final selectedDay = useState(todayDate);
    useOnAppLifecycleStateChange((previous, state) {
      if (state != AppLifecycleState.resumed || today != null) {
        return;
      }
      final current = DateTime.now();
      final newToday = ReadingLog.normalizeDate(current);
      if (newToday == ReadingLog.normalizeDate(now.value)) {
        return;
      }
      now.value = current;
      focusedMonth.value = monthKey(newToday);
      selectedDay.value = newToday;
      ref.invalidate(readingStreakProvider);
    });

    // ほかの画面（統計のタイル）から頼まれた日を選ぶ
    ref.listen(calendarDayRequestProvider, (previous, request) {
      if (request != null) {
        focusedMonth.value = monthKey(request.day);
        selectedDay.value = request.day;
      }
    });

    final monthLogs = ref.watch(monthlyReadingLogsProvider(focusedMonth.value));
    final logsByDay = <DateTime, List<ReadingLog>>{};
    for (final log in monthLogs.valueOrNull ?? const <ReadingLog>[]) {
      logsByDay.putIfAbsent(log.date, () => []).add(log);
    }

    final calendar = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: ReadingCalendar(
        month: focusedMonth.value,
        today: todayDate,
        selectedDay: selectedDay.value,
        logCounts: {
          for (final entry in logsByDay.entries) entry.key: entry.value.length,
        },
        onDaySelected: (day) => selectedDay.value = day,
        onMonthChanged: (month) => focusedMonth.value = month,
      ),
    );
    final records = [
      _ReadingStatsSection(
        month: focusedMonth.value,
        readingDays: logsByDay.length,
      ),
      const SizedBox(height: 8),
      _DayLogsSection(day: selectedDay.value),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.readingCalendar),
        centerTitle: true,
      ),
      floatingActionButton: FloatingActionButton.extended(
        // タブの画面はほかのタブと同時に存在するため、FAB ごとに別のタグにする
        heroTag: 'record_reading',
        onPressed: () => _showAddDialog(context, ref, selectedDay.value),
        icon: const Icon(Icons.edit_calendar),
        label: const Text(AppStrings.recordReading),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          // FABと最後の記録が重ならないよう下に余白を取る
          const padding = EdgeInsets.only(bottom: 88);
          // 広いときは、左にカレンダー、右に日数と選んだ日の記録を並べる
          if (constraints.maxWidth >= Breakpoints.twoPane) {
            return SingleChildScrollView(
              padding: padding,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: calendar),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: records,
                    ),
                  ),
                ],
              ),
            );
          }
          return ReadableWidth(
            builder: (context, margin) => ListView(
              padding: margin + padding,
              children: [calendar, const SizedBox(height: 8), ...records],
            ),
          );
        },
      ),
    );
  }

  Future<void> _showAddDialog(
    BuildContext context,
    WidgetRef ref,
    DateTime day,
  ) async {
    final books = ref.read(booksProvider).valueOrNull ?? const <Book>[];
    // 同じ日に同じ本（本の指定なしを含む）を2回記録しないよう、記録済みの本は選べなくする
    final logs =
        ref.read(monthlyReadingLogsProvider(monthKey(day))).valueOrNull ??
        const <ReadingLog>[];
    final recordedBookIds = {
      for (final log in logs)
        if (log.date == day) log.bookId,
    };
    final result = await showBookPickerSheet(
      context,
      title: AppStrings.recordReadingTitle(day),
      actionLabel: AppStrings.record,
      books: books,
      disabledBookIds: recordedBookIds,
    );
    if (result == null) {
      return;
    }
    try {
      await ref
          .read(monthlyReadingLogsProvider(monthKey(day)).notifier)
          .addLog(date: day, bookId: result.bookId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.readingRecorded(day))),
        );
      }
    } on DuplicateReadingLogException {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppStrings.readingAlreadyRecorded)),
        );
      }
    } catch (e, stackTrace) {
      _log.error('読書記録の追加に失敗', e, stackTrace);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text(AppStrings.recordFailed)));
      }
    }
  }
}

/// 読書統計（表示中の月の読書日数・連続読書日数）
class _ReadingStatsSection extends ConsumerWidget {
  const _ReadingStatsSection({required this.month, required this.readingDays});

  final DateTime month;
  final int readingDays;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streak = ref.watch(readingStreakProvider).valueOrNull;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: _StatTile(
              icon: Icons.calendar_today,
              label: AppStrings.monthlyReadingDays(month.month),
              value: AppStrings.dayCount(readingDays),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _StatTile(
              icon: Icons.local_fire_department,
              label: AppStrings.readingStreak,
              value: streak != null ? AppStrings.dayCount(streak) : '-',
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: Theme.of(context).textTheme.bodySmall),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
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

/// 選択日の記録一覧
class _DayLogsSection extends ConsumerWidget {
  const _DayLogsSection({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 選択日が表示中の月と異なる場合もあるため、選択日の月の記録を取得する
    final logsAsync = ref.watch(monthlyReadingLogsProvider(monthKey(day)));
    final books = ref.watch(booksProvider).valueOrNull ?? const <Book>[];
    final booksById = {for (final book in books) book.id: book};

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppStrings.dayLogsTitle(day),
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          logsAsync.when(
            data: (logs) {
              final dayLogs = logs.where((log) => log.date == day).toList();
              if (dayLogs.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    AppStrings.noLogsForDay,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                );
              }
              return Column(
                children: [
                  for (final log in dayLogs)
                    Card(
                      child: ListTile(
                        leading: _LogLeading(book: booksById[log.bookId]),
                        title: Text(_bookLabel(log, booksById)),
                        // 本の更新から自動で付いた記録は小さな印を出す
                        subtitle: log.source == ReadingLogSource.auto
                            ? const _AutoLoggedLabel()
                            : null,
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: AppStrings.deleteLog,
                          onPressed: () => _confirmDelete(context, ref, log),
                        ),
                      ),
                    ),
                ],
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Text(
              AppStrings.logLoadError,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }

  String _bookLabel(ReadingLog log, Map<String, Book> booksById) {
    if (log.bookId == null) {
      return AppStrings.noBookSpecified;
    }
    // 本の削除直後はキャッシュに bookId が残っている場合がある
    final title = booksById[log.bookId]?.title;
    return title != null ? '「$title」' : AppStrings.deletedBook;
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    ReadingLog log,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(AppStrings.deleteLog),
        content: const Text(AppStrings.deleteLogConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text(AppStrings.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    try {
      await ref
          .read(monthlyReadingLogsProvider(monthKey(log.date)).notifier)
          .deleteLog(log);
    } catch (e, stackTrace) {
      _log.error('読書記録の削除に失敗', e, stackTrace);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppStrings.logDeleteError)),
        );
      }
    }
  }
}

/// 自動で付いた記録の印
class _AutoLoggedLabel extends StatelessWidget {
  const _AutoLoggedLabel();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      children: [
        Icon(Icons.auto_awesome, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          AppStrings.autoLogged,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
        ),
      ],
    );
  }
}

/// 記録の一覧の先頭（本があれば小さな表紙、本の指定なし・削除した本はアイコン）
class _LogLeading extends StatelessWidget {
  const _LogLeading({required this.book});

  final Book? book;

  @override
  Widget build(BuildContext context) {
    final book = this.book;
    if (book == null) {
      return const SizedBox(
        width: 32,
        height: 44,
        child: Center(child: Icon(Icons.menu_book)),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        width: 32,
        height: 44,
        child: BookCoverImage(book: book, iconSize: 18),
      ),
    );
  }
}
