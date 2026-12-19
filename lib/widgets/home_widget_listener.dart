import 'dart:async';

import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/home_widget_provider.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/screens/book_detail_screen.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('HomeWidget');

/// ホーム画面のウィジェットを最新に保ち、ウィジェットのタップで本の詳細画面を開く
///
/// 本や読書記録が変わったとき・アプリに戻ってきたときにウィジェットを作り直す。
/// MaterialApp の builder で全体を包む（[navigatorKey] は MaterialApp に渡したもの）。
class HomeWidgetListener extends HookConsumerWidget {
  const HomeWidgetListener({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(homeWidgetServiceProvider);
    void sync() => unawaited(ref.read(homeWidgetSyncProvider).sync());

    // ウィジェットを使えない端末では、読書記録などを読みにいかない
    if (service.isSupported) {
      ref
        ..listen(booksProvider, (previous, next) {
          if (next.hasValue) {
            sync();
          }
        })
        // 読書記録を足したり消したりすると連続読書日数が読み直される
        ..listen(readingStreakProvider, (previous, next) {
          if (next.hasValue) {
            sync();
          }
        });
    }

    useOnAppLifecycleStateChange((previous, state) {
      if (state == AppLifecycleState.resumed) {
        sync();
      }
    });

    useEffect(() {
      if (!service.isSupported) {
        return null;
      }
      final subscription = service.bookLaunches().listen(
        (bookId) {
          final navigator = navigatorKey.currentState;
          if (navigator == null) {
            return;
          }
          // 何度タップしても詳細画面が重ならないよう、本棚に戻ってから開く
          navigator.popUntil((route) => route.isFirst);
          unawaited(
            navigator.push(
              MaterialPageRoute<void>(
                builder: (context) => BookDetailScreen(bookId: bookId),
              ),
            ),
          );
        },
        onError: (Object e, StackTrace stackTrace) =>
            _log.error('ウィジェットのタップを受け取れなかった', e, stackTrace),
      );
      return subscription.cancel;
    }, [service]);

    return child;
  }
}
