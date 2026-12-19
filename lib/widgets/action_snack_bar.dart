import 'package:material_ui/material_ui.dart';

/// ボタン（取り消す など）付きの SnackBar を、押す時間が足りるよう長めに出す時間
const actionSnackBarDuration = Duration(seconds: 6);

/// ボタン付きの SnackBar を作る
///
/// SnackBar は action を付けると、初期値では時間がたっても消えない（persist）。
/// ボタンを押さないと消えず、ほかの画面にも残ってしまうので、表示時間がたったら消す。
/// スクリーンリーダーなどを使っているとき（accessibleNavigation）は、
/// ボタンを押す前に消えないよう今までどおり残す。
SnackBar actionSnackBar(
  BuildContext context, {
  required Widget content,
  required String actionLabel,
  required VoidCallback onPressed,
  VoidCallback? onVisible,
}) {
  return SnackBar(
    content: content,
    duration: actionSnackBarDuration,
    persist: MediaQuery.accessibleNavigationOf(context),
    onVisible: onVisible,
    action: SnackBarAction(label: actionLabel, onPressed: onPressed),
  );
}
