import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// 本棚の表示方法
enum ShelfLayout {
  /// 2列で表紙を大きく並べる（今までの表示）
  largeGrid,

  /// 3列以上で表紙を小さく並べる（冊数が多いとき向け）
  smallGrid,

  /// 1行に1冊（小さな表紙・タイトル・著者・ステータス）
  list,
}

/// 本棚の表示方法（端末に保存する）
class ShelfLayoutNotifier extends Notifier<ShelfLayout> {
  static const _key = 'shelf_layout';

  @override
  ShelfLayout build() {
    final saved = ref.read(sharedPreferencesProvider).getString(_key);
    return ShelfLayout.values.firstWhere(
      (layout) => layout.name == saved,
      orElse: () => ShelfLayout.largeGrid,
    );
  }

  /// 表示方法を変えて保存する
  Future<void> setLayout(ShelfLayout layout) async {
    state = layout;
    await ref.read(sharedPreferencesProvider).setString(_key, layout.name);
  }
}

final shelfLayoutProvider = NotifierProvider<ShelfLayoutNotifier, ShelfLayout>(
  ShelfLayoutNotifier.new,
);

/// シリーズ（同じシリーズ名の本）を本棚で1つにまとめるか（端末に保存する）
///
/// 初期値はオン。シリーズ名が同じ本が2冊以上あるときだけまとめるので、
/// シリーズ名を入れていない本の表示は変わらない。
class GroupSeriesNotifier extends Notifier<bool> {
  static const _key = 'shelf_group_series';

  @override
  bool build() => ref.read(sharedPreferencesProvider).getBool(_key) ?? true;

  /// オン・オフを変えて保存する
  Future<void> setEnabled({required bool enabled}) async {
    state = enabled;
    await ref.read(sharedPreferencesProvider).setBool(_key, enabled);
  }
}

final groupSeriesProvider = NotifierProvider<GroupSeriesNotifier, bool>(
  GroupSeriesNotifier.new,
);
