/// 画面の並べ方を切り替える広さ（論理ピクセル）
///
/// 「iPad かどうか」ではなく、使える幅で切り替える（画面を分けて使うときも同じように効くように）。
abstract final class Breakpoints {
  /// これ以上なら、ナビゲーションを下ではなく左の縦の列にする
  static const navigationRail = 600.0;

  /// これ以上なら、中身を左右2つに分けて並べる（本棚と詳細・統計・カレンダー）
  static const twoPane = 840.0;

  /// 文章を読む・入力する画面の、中身の幅の上限
  static const readableWidth = 640.0;

  /// 本棚の「リスト」の1列に最低限ほしい幅（この幅が入る数だけ列を増やす）
  static const listColumnWidth = 360.0;
}
