import 'package:hooks_riverpod/hooks_riverpod.dart';

/// メイン画面のタブ（並び順）
enum MainTab { bookshelf, calendar, statistics, settings }

/// 選んでいるタブ
final mainTabProvider = StateProvider.autoDispose<MainTab>(
  (ref) => MainTab.bookshelf,
);

/// カレンダーで [day] を出すように頼む
///
/// 同じ日を続けて頼んでも届くよう、値ではなく頼むたびに別のものとして扱う。
class CalendarDayRequest {
  CalendarDayRequest(this.day);

  final DateTime day;
}

/// ほかの画面からカレンダーへの頼みごと（カレンダーの画面が受け取る）
final calendarDayRequestProvider = StateProvider<CalendarDayRequest?>(
  (ref) => null,
);

/// カレンダーのタブに移り、[day] を選ぶ
void showCalendarDay(WidgetRef ref, DateTime day) {
  ref.read(calendarDayRequestProvider.notifier).state = CalendarDayRequest(day);
  ref.read(mainTabProvider.notifier).state = MainTab.calendar;
}
