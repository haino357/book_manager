import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/auto_reading_log_provider.dart';
import 'package:book_manager/widgets/action_snack_bar.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 出した SnackBar を閉じるためのもの
typedef SnackBarController =
    ScaffoldFeatureController<SnackBar, SnackBarClosedReason>;

/// 「カレンダーに記録しました」のバナーを、画面を移ったら消すためのもの
///
/// バナーはアプリ全体の ScaffoldMessenger に出すので、そのままだと
/// 関係のない画面にも「取り消す」が残る。
class AutoReadingLogBanner {
  /// 表示し終えたバナー（出ていなければ null）
  SnackBarController? _visible;

  /// バナーが出たことを覚える（閉じたら忘れる）
  void markVisible(SnackBarController controller) {
    _visible = controller;
    unawaited(
      controller.closed.then((_) {
        if (identical(_visible, controller)) {
          _visible = null;
        }
      }),
    );
  }

  /// 出ているバナーを消す
  ///
  /// 出始める前（表示のアニメーション中）のバナーは消さない。
  /// 本を保存してすぐ前の画面に戻るときに、出したばかりのバナーを消さないため。
  void dismiss() {
    final controller = _visible;
    _visible = null;
    controller?.close();
  }
}

final autoReadingLogBannerProvider = Provider<AutoReadingLogBanner>(
  (ref) => AutoReadingLogBanner(),
);

/// 画面を移ったら（push / pop など）、自動記録のバナーを消す
///
/// ダイアログやボトムシートの開け閉めでは消さない。
class AutoReadingLogBannerObserver extends NavigatorObserver {
  AutoReadingLogBannerObserver(this.banner);

  final AutoReadingLogBanner banner;

  void _onChanged(Route<dynamic>? route) {
    if (route is PageRoute) {
      banner.dismiss();
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _onChanged(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _onChanged(route);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _onChanged(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _onChanged(newRoute);
  }
}

/// アプリの Navigator に渡すオブザーバー（作り直さないよう Provider で持つ）
final autoReadingLogBannerObserverProvider =
    Provider<AutoReadingLogBannerObserver>(
      (ref) =>
          AutoReadingLogBannerObserver(ref.watch(autoReadingLogBannerProvider)),
    );

/// 読書記録を自動で付けたら「カレンダーに記録しました」と「取り消す」を出す
///
/// どの画面で本を更新しても出るよう、MaterialApp の builder で全体を包む
/// （ScaffoldMessenger の下に置くこと）。表示時間がたつか、画面・タブを移ったら消える。
class AutoReadingLogListener extends ConsumerWidget {
  const AutoReadingLogListener({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(autoReadingLogEventProvider, (previous, event) {
      if (event == null) {
        return;
      }
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger == null) {
        return;
      }
      final banner = ref.read(autoReadingLogBannerProvider);
      final days = [for (final log in event.logs) log.date]..sort();
      late final SnackBarController controller;
      messenger.hideCurrentSnackBar();
      controller = messenger.showSnackBar(
        actionSnackBar(
          context,
          content: Text(AppStrings.autoReadingLogged(days)),
          actionLabel: AppStrings.undo,
          onPressed: () =>
              unawaited(ref.read(autoReadingLoggerProvider).undo(event)),
          onVisible: () => banner.markVisible(controller),
        ),
      );
    });
    return child;
  }
}
