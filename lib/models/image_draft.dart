import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// 入力画面で付けている画像（保存済みのファイル名か、撮った・選んだ一時ファイル）
///
/// メモの写真・表紙の写真の入力画面で使う。
@immutable
class ImageDraft {
  /// すでに保存してある画像
  const ImageDraft.saved(String this.fileName) : tempPath = null;

  /// 撮った・選んだばかりの画像（保存するときにアプリのフォルダに写す）
  const ImageDraft.picked(String this.tempPath) : fileName = null;

  final String? fileName;
  final String? tempPath;

  /// 表示に使うファイル
  File fileIn(Directory directory) =>
      File(tempPath ?? p.join(directory.path, fileName));

  @override
  bool operator ==(Object other) =>
      other is ImageDraft &&
      other.fileName == fileName &&
      other.tempPath == tempPath;

  @override
  int get hashCode => Object.hash(fileName, tempPath);
}
