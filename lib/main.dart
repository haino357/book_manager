import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/screens/main_screen.dart';
import 'package:book_manager/utils/app_theme.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 最初の画面から保存済みのテーマで表示するため、先に読み込んでおく
  final preferences = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      child: const BookManagerApp(),
    ),
  );
}

class BookManagerApp extends ConsumerWidget {
  const BookManagerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: AppStrings.appTitle,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      home: const MainScreen(),
    );
  }
}
