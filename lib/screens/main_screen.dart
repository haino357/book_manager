import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/screens/home_screen.dart';
import 'package:book_manager/screens/reading_calendar_screen.dart';
import 'package:book_manager/screens/settings_screen.dart';
import 'package:book_manager/screens/statistics_screen.dart';
import 'package:book_manager/widgets/auto_reading_log_listener.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// メイン画面（ボトムナビゲーション付き）
///
/// ナビゲーションには切り替えて見る画面だけを置く。本の追加は本棚の画面のボタンから行う。
class MainScreen extends HookConsumerWidget {
  const MainScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedIndex = useState(0);

    return Scaffold(
      // タブを切り替えても各画面の状態（検索文字・表示中の月など）を保つ
      body: IndexedStack(
        index: selectedIndex.value,
        children: const [
          HomeScreen(),
          ReadingCalendarScreen(),
          StatisticsScreen(),
          SettingsScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex.value,
        onDestinationSelected: (index) {
          // タブを移ったら、自動記録のバナー（取り消す付き）を消す
          ref.read(autoReadingLogBannerProvider).dismiss();
          selectedIndex.value = index;
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.library_books_outlined),
            selectedIcon: Icon(Icons.library_books),
            label: AppStrings.navBookshelf,
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: AppStrings.navCalendar,
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: AppStrings.navStatistics,
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: AppStrings.navSettings,
          ),
        ],
      ),
    );
  }
}
