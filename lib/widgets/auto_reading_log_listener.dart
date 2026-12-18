import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/auto_reading_log_provider.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 読書記録を自動で付けたら「カレンダーに記録しました」と「取り消す」を出す
///
/// どの画面で本を更新しても出るよう、MaterialApp の builder で全体を包む
/// （ScaffoldMessenger の下に置くこと）。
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
      final days = [for (final log in event.logs) log.date]..sort();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(AppStrings.autoReadingLogged(days)),
            action: SnackBarAction(
              label: AppStrings.undo,
              onPressed: () =>
                  unawaited(ref.read(autoReadingLoggerProvider).undo(event)),
            ),
          ),
        );
    });
    return child;
  }
}
