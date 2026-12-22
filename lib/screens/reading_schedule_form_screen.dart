import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/models/reading_schedule.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/clock_provider.dart';
import 'package:book_manager/providers/reading_reminder_provider.dart';
import 'package:book_manager/providers/reading_schedule_provider.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/utils/reading_schedule_plan.dart';
import 'package:book_manager/widgets/book_picker_sheet.dart';
import 'package:book_manager/widgets/notification_settings_parts.dart';
import 'package:book_manager/widgets/readable_width.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('ReadingSchedule');

/// 読書の予定の追加・編集画面
class ReadingScheduleFormScreen extends HookConsumerWidget {
  const ReadingScheduleFormScreen({super.key, this.schedule});

  /// 編集する予定（null なら追加）
  final ReadingSchedule? schedule;

  bool get isEditing => schedule != null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clock = ref.watch(clockProvider);
    final formKey = useMemoized(() => GlobalKey<FormState>());
    final initial = useMemoized(
      () =>
          schedule ??
          ReadingSchedule(
            title: '',
            hour: 21,
            minute: 0,
            weekdays: ReadingSchedule.everyDay,
            createdAt: clock(),
          ),
    );
    final draft = useState(initial);
    // 「1回だけ」と「くり返す」を行き来しても、選んだ曜日と日付を残す
    final weekdays = useState(
      initial.isRepeating ? initial.weekdays : ReadingSchedule.everyDay,
    );
    final date = useState(initial.date ?? ReadingLog.normalizeDate(clock()));
    final titleController = useTextEditingController(text: initial.title);
    final durationController = useTextEditingController(
      text: initial.durationMinutes?.toString() ?? '',
    );
    final isSaving = useState(false);

    final books = ref.watch(booksProvider).valueOrNull ?? const <Book>[];
    final book = books.where((b) => b.id == draft.value.bookId).firstOrNull;
    final isRepeating = draft.value.isRepeating;
    final next = nextScheduleTime(draft.value, clock());

    void setWeekdays(Set<int> days) {
      weekdays.value = days;
      draft.value = draft.value.copyWith(weekdays: days, date: null);
    }

    void setDate(DateTime day) {
      date.value = day;
      draft.value = draft.value.copyWith(weekdays: const {}, date: day);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isEditing
              ? AppStrings.editReadingSchedule
              : AppStrings.addReadingSchedule,
        ),
        centerTitle: true,
        actions: [
          if (isEditing)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: AppStrings.deleteReadingSchedule,
              onPressed: () => unawaited(_delete(context, ref)),
            ),
        ],
      ),
      body: Form(
        key: formKey,
        child: ReadableWidth(
          builder: (context, margin) => ListView(
            padding: margin + const EdgeInsets.symmetric(vertical: 16),
            children: [
              _Padded(
                TextFormField(
                  controller: titleController,
                  maxLength: 50,
                  decoration: const InputDecoration(
                    labelText: AppStrings.readingScheduleName,
                    hintText: AppStrings.readingScheduleNameHint,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _Padded(
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: true,
                      icon: Icon(Icons.repeat),
                      label: Text(AppStrings.readingScheduleRepeat),
                    ),
                    ButtonSegment(
                      value: false,
                      icon: Icon(Icons.event_outlined),
                      label: Text(AppStrings.readingScheduleOnce),
                    ),
                  ],
                  selected: {isRepeating},
                  showSelectedIcon: false,
                  onSelectionChanged: (selection) => selection.first
                      ? setWeekdays(weekdays.value)
                      : setDate(date.value),
                ),
              ),
              const SizedBox(height: 12),
              if (isRepeating)
                _Padded(
                  _WeekdayPicker(
                    weekdays: draft.value.weekdays,
                    onChanged: setWeekdays,
                  ),
                )
              else
                ListTile(
                  leading: const Icon(Icons.event_outlined),
                  title: const Text(AppStrings.readingScheduleDate),
                  trailing: Text(
                    AppStrings.dateWithWeekday(date.value),
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  onTap: () => unawaited(
                    _pickDate(context, clock(), date.value, setDate),
                  ),
                ),
              NotificationTimeTile(
                hour: draft.value.hour,
                minute: draft.value.minute,
                onChanged: ({required hour, required minute}) async =>
                    draft.value = draft.value.copyWith(
                      hour: hour,
                      minute: minute,
                    ),
              ),
              ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: const Text(AppStrings.readingScheduleBook),
                subtitle: Text(book?.title ?? AppStrings.noBookSpecified),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => unawaited(_pickBook(context, books, draft)),
              ),
              const SizedBox(height: 8),
              _Padded(
                TextFormField(
                  controller: durationController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                  ],
                  decoration: const InputDecoration(
                    labelText: AppStrings.readingScheduleDuration,
                    hintText: AppStrings.readingScheduleDurationHint,
                    suffixText: AppStrings.minuteUnit,
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => int.tryParse(value ?? '') == 0
                      ? AppStrings.readingScheduleDurationInvalid
                      : null,
                ),
              ),
              const SizedBox(height: 16),
              _Padded(
                NotificationNote(
                  next == null
                      ? AppStrings.readingSchedulePast
                      : AppStrings.notificationNext(next),
                ),
              ),
              const SizedBox(height: 16),
              _Padded(
                FilledButton.icon(
                  onPressed: isSaving.value
                      ? null
                      : () => unawaited(
                          _save(
                            context,
                            ref,
                            formKey,
                            draft.value.copyWith(
                              title: titleController.text.trim(),
                              durationMinutes: int.tryParse(
                                durationController.text,
                              ),
                              // 削除された本は指定しない
                              bookId: book?.id,
                            ),
                            isSaving,
                          ),
                        ),
                  icon: const Icon(Icons.save),
                  label: Text(isEditing ? AppStrings.update : AppStrings.save),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate(
    BuildContext context,
    DateTime now,
    DateTime current,
    ValueChanged<DateTime> onPicked,
  ) async {
    final today = ReadingLog.normalizeDate(now);
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isBefore(today) ? today : current,
      firstDate: today,
      lastDate: DateTime(today.year + 1, today.month, today.day),
    );
    if (picked != null) {
      onPicked(picked);
    }
  }

  Future<void> _pickBook(
    BuildContext context,
    List<Book> books,
    ValueNotifier<ReadingSchedule> draft,
  ) async {
    final result = await showBookPickerSheet(
      context,
      title: AppStrings.readingScheduleBook,
      actionLabel: AppStrings.select,
      books: books,
      initialBookId: draft.value.bookId,
    );
    if (result != null && context.mounted) {
      draft.value = draft.value.copyWith(bookId: result.bookId);
    }
  }

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    GlobalKey<FormState> formKey,
    ReadingSchedule draft,
    ValueNotifier<bool> isSaving,
  ) async {
    if (!formKey.currentState!.validate()) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    if (nextScheduleTime(draft, ref.read(clockProvider)()) == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text(AppStrings.readingSchedulePast)),
      );
      return;
    }
    isSaving.value = true;
    // 過ぎてオフに見えていた予定も、日時を直したら知らせる
    final wasOver =
        schedule != null &&
        nextScheduleTime(schedule!, ref.read(clockProvider)()) == null;
    final toSave = draft.copyWith(
      title: draft.title.isEmpty
          ? AppStrings.readingScheduleDefaultName
          : draft.title,
      isEnabled: draft.isEnabled || wasOver,
    );
    try {
      if (toSave.isEnabled) {
        await _requestPermission(ref);
      }
      await ref.read(readingSchedulesProvider.notifier).save(toSave);
      if (context.mounted) {
        Navigator.of(context).pop();
      }
      return;
    } on ReadingScheduleLimitException {
      messenger.showSnackBar(
        const SnackBar(content: Text(AppStrings.readingScheduleLimit)),
      );
    } on Object catch (e, stackTrace) {
      _log.error('読書の予定の保存に失敗', e, stackTrace);
      messenger.showSnackBar(
        const SnackBar(content: Text(AppStrings.readingScheduleSaveError)),
      );
    }
    if (context.mounted) {
      isSaving.value = false;
    }
  }

  /// 通知の許可を求める（許可されなくても予定は保存し、一覧で案内する）
  Future<void> _requestPermission(WidgetRef ref) async {
    try {
      await ref.read(localNotificationServiceProvider).requestPermission();
      ref.invalidate(notificationPermissionProvider);
    } on Object catch (e, stackTrace) {
      _log.error('通知の許可を求められなかった', e, stackTrace);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(AppStrings.deleteReadingSchedule),
        content: Text(AppStrings.deleteReadingScheduleConfirm(schedule!.title)),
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
    if (confirmed != true || !context.mounted) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(readingSchedulesProvider.notifier).delete(schedule!.id);
      if (context.mounted) {
        Navigator.of(context).pop();
      }
    } on Object catch (e, stackTrace) {
      _log.error('読書の予定の削除に失敗', e, stackTrace);
      messenger.showSnackBar(
        const SnackBar(content: Text(AppStrings.readingScheduleDeleteError)),
      );
    }
  }
}

class _Padded extends StatelessWidget {
  const _Padded(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: child,
  );
}

/// くり返す曜日（毎日・平日・週末はまとめて選べる）
class _WeekdayPicker extends StatelessWidget {
  const _WeekdayPicker({required this.weekdays, required this.onChanged});

  final Set<int> weekdays;
  final ValueChanged<Set<int>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          children: [
            for (final days in const [
              ReadingSchedule.everyDay,
              ReadingSchedule.workdays,
              ReadingSchedule.weekend,
            ])
              ChoiceChip(
                label: Text(AppStrings.weekdaysLabel(days)),
                showCheckmark: false,
                selected:
                    weekdays.length == days.length &&
                    weekdays.containsAll(days),
                onSelected: (_) => onChanged(days),
              ),
          ],
        ),
        WeekdayChips(
          weekdays: weekdays,
          onToggle: (weekday) {
            final days = weekdays.contains(weekday)
                ? weekdays.difference({weekday})
                : {...weekdays, weekday};
            // 最後の1つは外さない
            if (days.isNotEmpty) {
              onChanged(days);
            }
          },
        ),
      ],
    );
  }
}
