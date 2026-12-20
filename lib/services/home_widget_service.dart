import 'dart:async';
import 'dart:io';

import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/utils/home_widget_data.dart';
import 'package:home_widget/home_widget.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('HomeWidget');

/// ホーム画面のウィジェットとのやり取り（Android・iOS）
class HomeWidgetService {
  /// Android の AppWidgetProvider のクラス名（パッケージ名を含む）
  static const _androidProviders = [
    'io.github.haino357.tsundoku.ReadingWidgetSmallProvider',
    'io.github.haino357.tsundoku.ReadingWidgetMediumProvider',
  ];

  /// iOS のウィジェットの kind（ios/ReadingWidget/ReadingWidget.swift と合わせる）
  static const _iosKinds = ['ReadingWidgetSmall', 'ReadingWidgetMedium'];

  /// iOS でアプリとウィジェットが情報を受け渡す App Group
  static const _iosAppGroupId = 'group.io.github.haino357.tsundoku';

  var _appGroupReady = false;

  /// 表紙の画像の幅（ウィジェットの表示に十分な大きさに縮める）
  static const _coverWidth = 240;

  /// この端末でウィジェットを使えるか
  bool get isSupported => Platform.isAndroid || Platform.isIOS;

  /// iOS では、保存する前に App Group を設定する
  Future<void> _ensureAppGroup() async {
    if (_appGroupReady || !Platform.isIOS) {
      return;
    }
    await HomeWidget.setAppGroupId(_iosAppGroupId);
    _appGroupReady = true;
  }

  /// 情報を保存する
  Future<void> saveData(Map<String, Object> data) async {
    await _ensureAppGroup();
    for (final MapEntry(:key, :value) in data.entries) {
      await HomeWidget.saveWidgetData<Object>(key, value);
    }
  }

  /// 表紙の画像を保存する（URL が無い・読み込めないときは消す）
  ///
  /// 撮った・選んだ表紙の写真（[file]）があればそれを、無ければ [url] の画像を使う。
  Future<void> saveCover({String? url, File? file}) async {
    await _ensureAppGroup();
    final ImageProvider<Object> image;
    if (file != null) {
      image = FileImage(file);
    } else if (url != null) {
      image = NetworkImage(url);
    } else {
      await HomeWidget.saveWidgetData<String>(HomeWidgetKeys.cover, null);
      return;
    }
    try {
      await HomeWidget.saveImage(
        HomeWidgetKeys.cover,
        ResizeImage(image, width: _coverWidth),
      );
    } on Object catch (e, stackTrace) {
      _log.warning('ウィジェットの表紙を保存できなかった', e, stackTrace);
      await HomeWidget.saveWidgetData<String>(HomeWidgetKeys.cover, null);
    }
  }

  /// ウィジェットを描き直す
  Future<void> update() async {
    if (Platform.isIOS) {
      for (final kind in _iosKinds) {
        await HomeWidget.updateWidget(iOSName: kind);
      }
      return;
    }
    for (final name in _androidProviders) {
      await HomeWidget.updateWidget(qualifiedAndroidName: name);
    }
  }

  /// [times] にウィジェットを描き直すよう予約する（日付が変わったときのため）
  ///
  /// Android だけ。iOS はウィジェットのタイムラインに 0 時の表示を入れている。
  Future<void> scheduleUpdates(List<DateTime> times) async {
    if (!Platform.isAndroid) {
      return;
    }
    for (final name in _androidProviders) {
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
