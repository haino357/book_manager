import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/utils/date_formatter.dart';
import 'package:material_ui/material_ui.dart';

/// タップで日付を選ぶ入力欄
///
/// [clearable] が true のときは、日付が入っていればクリアボタンを表示する。
class DatePickerField extends StatelessWidget {
  const DatePickerField({
    super.key,
    required this.label,
    required this.date,
    required this.onDateChanged,
    this.clearable = false,
  });

  final String label;
  final DateTime? date;
  final ValueChanged<DateTime?> onDateChanged;
  final bool clearable;

  @override
  Widget build(BuildContext context) {
    final displayText = date != null ? formatDate(date!) : AppStrings.notSet;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: date ?? DateTime.now(),
            firstDate: DateTime(2000),
            lastDate: DateTime.now(),
          );
          if (picked != null) {
            onDateChanged(picked);
          }
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            suffixIcon: clearable && date != null
                ? IconButton(
                    onPressed: () => onDateChanged(null),
                    icon: const Icon(Icons.clear),
                    tooltip: AppStrings.clearDate,
                  )
                : const Icon(Icons.calendar_today),
          ),
          child: Text(displayText),
        ),
      ),
    );
  }
}
