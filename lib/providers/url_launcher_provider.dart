import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// 外部URLを開く関数の型（開けなかった場合は false を返す）
typedef UrlLauncher = Future<bool> Function(Uri uri);

/// 外部URLを開く関数のプロバイダー
///
/// テストではoverrideして、実際にブラウザを起動しないようにする。
final urlLauncherProvider = Provider<UrlLauncher>((ref) {
  return (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
});
