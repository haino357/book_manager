import 'package:flutter/services.dart';

/// アプリの環境（ビルドの種類。`--flavor` で決まる）
enum AppEnvironment {
  /// 開発用（本番と同じ端末に、別のアプリとして入る）
  dev(iosAppGroupId: 'group.io.github.haino357.tsundoku.dev'),

  /// 本番（ストアに出す・普段使いのアプリ）
  prod(iosAppGroupId: 'group.io.github.haino357.tsundoku');

  const AppEnvironment({required this.iosAppGroupId});

  /// `--flavor` の名前から環境を決める（分からないときは開発用とみなす）
  factory AppEnvironment.fromFlavor(String? flavor) =>
      flavor == prod.name ? prod : dev;

  /// 今動いているアプリの環境
  static final current = AppEnvironment.fromFlavor(appFlavor);

  /// iOS でアプリとウィジェットが情報を受け渡す App Group
  ///
  /// Xcode のビルド設定の APP_GROUP_ID（ios/Runner.xcodeproj）と合わせる。
  final String iosAppGroupId;

  bool get isDev => this == dev;
}
