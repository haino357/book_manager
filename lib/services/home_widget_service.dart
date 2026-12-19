import 'dart:async';
import 'dart:io';

import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/utils/home_widget_data.dart';
import 'package:home_widget/home_widget.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('HomeWidget');

/// ホーム画面のウィジェットとのやり取り
///
/// 今は Android だけ。iOS は WidgetKit の拡張と App Group を用意してから対応する（#115）。
class HomeWidgetService {
  /// Android の AppWidgetProvider のクラス名（パッケージ名を含む）
  static const _providers = [
    'com.book_manager.book_manager.ReadingWidgetSmallProvider',
    'com.book_manager.book_manager.ReadingWidgetMediumProvider',
  ];

  /// 表紙の画像の幅（ウィジェットの表示に十分な大きさに縮める）
  static const _coverWidth = 240;

  /// この端末でウィジェットを使えるか
  bool get isSupported => Platform.isAndroid;

  /// 情報を保存する
  Future<void> saveData(Map<String, Object> data) async {
    for (final MapEntry(:key, :value) in data.entries) {
      await HomeWidget.saveWidgetData<Object>(key, value);
    }
  }

  /// 表紙の画像を保存する（URL が無い・読み込めないときは消す）
  Future<void> saveCover(String? url) async {
    if (url == null) {
      await HomeWidget.saveWidgetData<String>(HomeWidgetKeys.cover, null);
      return;
    }
    try {
      await HomeWidget.saveImage(
        HomeWidgetKeys.cover,
        ResizeImage(NetworkImage(url), width: _coverWidth),
      );
    } on Object catch (e, stackTrace) {
      _log.warning('ウィジェットの表紙を保存できなかった', e, stackTrace);
      await HomeWidget.saveWidgetData<String>(HomeWidgetKeys.cover, null);
    }
  }

  /// ウィジェットを描き直す
  Future<void> update() async {
    for (final name in _providers) {
      await HomeWidget.updateWidget(qualifiedAndroidName: name);
    }
  }

  /// [times] にウィジェットを描き直すよう予約する（日付が変わったときのため）
  Future<void> scheduleUpdates(List<DateTime> times) async {
    for (final name in _providers) {
      await HomeWidget.scheduleWidgetUpdates(times, qualifiedAndroidName: name);
    }
  }

  /// ウィジェットのタップで開く本の ID（アプリの起動時の分も含む）
  Stream<String> bookLaunches() => HomeWidget.launches(bookIdFromWidgetUri);
}

/// ウィジェットのタップで渡される URI（tsundoku://book/{本のID}）から本の ID を取り出す
String? bookIdFromWidgetUri(Uri uri) {
  if (uri.scheme != 'tsundoku' || uri.host != 'book') {
    return null;
  }
  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  return segments.length == 1 ? segments.single : null;
}
