import 'package:material_ui/material_ui.dart';

/// アプリのテーマ（ライト・ダーク共通の設定）
///
/// 色はテーマ色（インディゴ）から生成した ColorScheme を使う。画面側では
/// `Colors.grey` などを直接使わず、`colorScheme.onSurfaceVariant` などの
/// 役割の色を使うと、ライト・ダークのどちらでも読みやすくなる。
ThemeData buildAppTheme(Brightness brightness) {
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: Colors.indigo,
      brightness: brightness,
    ),
    useMaterial3: true,
    appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
    cardTheme: CardThemeData(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    // 広い画面でも横に広がりすぎないようにする（Material 3 の上限）
    dialogTheme: const DialogThemeData(
      constraints: BoxConstraints(minWidth: 280, maxWidth: 560),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      filled: true,
    ),
  );
}
