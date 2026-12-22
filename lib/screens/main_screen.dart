import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/screens/home_screen.dart';
import 'package:book_manager/screens/reading_calendar_screen.dart';
import 'package:book_manager/screens/settings_screen.dart';
import 'package:book_manager/screens/statistics_screen.dart';
import 'package:book_manager/utils/breakpoints.dart';
import 'package:book_manager/widgets/auto_reading_log_listener.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _destinations = [
  (
    icon: Icons.library_books_outlined,
    selectedIcon: Icons.library_books,
    label: AppStrings.navBookshelf,
  ),
  (
    icon: Icons.calendar_month_outlined,
    selectedIcon: Icons.calendar_month,
    label: AppStrings.navCalendar,
  ),
  (
    icon: Icons.bar_chart_outlined,
    selectedIcon: Icons.bar_chart,
    label: AppStrings.navStatistics,
  ),
  (
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
    label: AppStrings.navSettings,
  ),
];

/// メイン画面（ナビゲーション付き。狭い画面では下、広い画面では左の縦の列）
///
/// ナビゲーションには切り替えて見る画面だけを置く。本の追加は本棚の画面のボタンから行う。
class MainScreen extends HookConsumerWidget {
  const MainScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedIndex = useState(0);

    void select(int index) {
      // タブを移ったら、自動記録のバナー（取り消す付き）を消す
      ref.read(autoReadingLogBannerProvider).dismiss();
      selectedIndex.value = index;
    }

    final useRail =
        MediaQuery.sizeOf(context).width >= Breakpoints.navigationRail;

    return Scaffold(
      body: Row(
        children: [
          if (useRail) ...[
            NavigationRail(
              selectedIndex: selectedIndex.value,
              onDestinationSelected: select,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final (:icon, :selectedIcon, :label) in _destinations)
                  NavigationRailDestination(
                    icon: Icon(icon),
                    selectedIcon: Icon(selectedIcon),
                    label: Text(label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
          ],
          // 広さが変わってナビゲーションの位置が変わっても、各画面の状態を保つ
          Expanded(
            key: const ValueKey('main_content'),
            // タブを切り替えても各画面の状態（検索文字・表示中の月など）を保つ
            child: IndexedStack(
              index: selectedIndex.value,
              children: const [
                HomeScreen(),
                ReadingCalendarScreen(),
                StatisticsScreen(),
                SettingsScreen(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: useRail
          ? null
          : NavigationBar(
              selectedIndex: selectedIndex.value,
              onDestinationSelected: select,
              destinations: [
                for (final (:icon, :selectedIcon, :label) in _destinations)
                  NavigationDestination(
                    icon: Icon(icon),
                    selectedIcon: Icon(selectedIcon),
                    label: label,
                  ),
              ],
            ),
    );
  }
}
