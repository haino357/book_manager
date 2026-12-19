import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// 使い方（チュートリアル）を見終えたか
///
/// 初めて起動したときだけ自動で出し、見終えたら（スキップを含む）保存する。
/// 設定画面の「使い方を見る」からは何度でも開ける。
class TutorialSeenNotifier extends Notifier<bool> {
  static const _key = 'tutorial_seen';

  @override
  bool build() => ref.read(sharedPreferencesProvider).getBool(_key) ?? false;

  /// 見終えたことを保存する
  Future<void> markSeen() async {
    state = true;
    await ref.read(sharedPreferencesProvider).setBool(_key, true);
  }
}

final tutorialSeenProvider = NotifierProvider<TutorialSeenNotifier, bool>(
  TutorialSeenNotifier.new,
);
