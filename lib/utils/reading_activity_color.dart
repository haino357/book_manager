import 'package:book_manager/utils/reading_activity.dart';
import 'package:material_ui/material_ui.dart';

/// 読書アクティビティの濃さの色
///
/// 読むほど背景から離れる色にする（ライトは濃く、ダークは明るく）。隣の段階との
/// 明るさの差と、カードの背景との差を確かめて選んだ値なので、変えるときは両方を見直す。
extension ReadingActivityLevelColor on ReadingActivityLevel {
  Color color(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    return switch (this) {
      ReadingActivityLevel.none => scheme.surfaceContainerHighest,
      ReadingActivityLevel.lowest =>
        isDark ? const Color(0xFF2A6B31) : const Color(0xFF6FBF73),
      ReadingActivityLevel.low =>
        isDark ? const Color(0xFF3C9345) : const Color(0xFF3F9B45),
      ReadingActivityLevel.high =>
        isDark ? const Color(0xFF62BD68) : const Color(0xFF24752B),
      ReadingActivityLevel.highest =>
        isDark ? const Color(0xFFA8E6AA) : const Color(0xFF0F4D17),
    };
  }
}
