import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/providers/tutorial_provider.dart';
import 'package:book_manager/screens/main_screen.dart';
import 'package:book_manager/screens/tutorial_screen.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/utils/app_theme.dart';
import 'package:book_manager/widgets/auto_reading_log_listener.dart';
import 'package:book_manager/widgets/home_widget_listener.dart';
import 'package:book_manager/widgets/reading_goal_celebration.dart';
import 'package:book_manager/widgets/reading_reminder_listener.dart';
import 'package:book_manager/widgets/status_bar_tap_guard.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _log = AppLogger('App');

/// アプリ全体の Navigator（ホーム画面のウィジェット・通知のタップで画面を開くため）
final _navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _recordUncaughtErrors();
  // 最初の画面から保存済みのテーマで表示するため、先に読み込んでおく
  final preferences = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      child: const BookManagerApp(),
    ),
  );
}

/// 捕まえていない例外をログに残す（画面の作成中の例外と、非同期処理の例外）
void _recordUncaughtErrors() {
  final presentError = FlutterError.onError;
  FlutterError.onError = (details) {
    _log.error('画面の処理で例外が発生', details.exception, details.stack);
    presentError?.call(details);
  };
  WidgetsBinding.instance.platformDispatcher.onError = (error, stackTrace) {
    _log.error('捕まえていない例外が発生', error, stackTrace);
    // ログに残したので処理済みとする（同じ内容を二重に出さない）
    return true;
  };
}

/// 最初の画面（初めて起動したときは使い方、それ以外は本棚）
class _AppHome extends ConsumerWidget {
  const _AppHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(tutorialSeenProvider)) {
      return const MainScreen();
    }
    void finish() =>
        unawaited(ref.read(tutorialSeenProvider.notifier).markSeen());
    // この機能を入れる前から使っている人（本がすでにある）には出さない
    return ref
        .watch(booksProvider)
        .when(
          data: (books) {
            if (books.isNotEmpty) {
              WidgetsBinding.instance.addPostFrameCallback((_) => finish());
              return const MainScreen();
            }
            return TutorialScreen(onFinished: finish);
          },
          loading: () => const Scaffold(),
          error: (error, stackTrace) => TutorialScreen(onFinished: finish),
        );
  }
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
      navigatorKey: _navigatorKey,
      // 画面を移ったら、自動記録のバナー（取り消す付き）を消す
      navigatorObservers: [ref.watch(autoReadingLogBannerObserverProvider)],
      home: const _AppHome(),
      // 本の更新から読書記録を自動で付けたことを、どの画面でも知らせる。
      // 読書の目標に届いたお祝いも出し、ホーム画面のウィジェットと毎日の読書通知も最新に保つ
      builder: (context, child) => HomeWidgetListener(
        navigatorKey: _navigatorKey,
        child: ReadingReminderListener(
          navigatorKey: _navigatorKey,
          child: AutoReadingLogListener(
            child: ReadingGoalCelebration(
              // iPad で、戻るボタンを押すと一覧が先頭へ戻るのを防ぐ
              child: StatusBarTapGuard(child: child ?? const SizedBox.shrink()),
            ),
          ),
        ),
      ),
    );
  }
}
