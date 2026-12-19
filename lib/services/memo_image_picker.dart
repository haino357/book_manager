import 'package:image_picker/image_picker.dart';

/// メモに付ける写真を撮る・選ぶ（テストでは差し替える）
///
/// 文字が読める大きさのまま容量を抑えるため、長い辺を [maxSide] px までに縮めた JPEG にする。
class MemoImagePicker {
  MemoImagePicker({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  /// 縮めたあとの長い辺の大きさ
  static const maxSide = 1600.0;

  /// JPEG の画質
  static const quality = 85;

  final ImagePicker _picker;

  /// カメラで撮る（やめたら null）。返すのは一時ファイルのパス
  Future<String?> takePhoto() async {
    final file = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: maxSide,
      maxHeight: maxSide,
      imageQuality: quality,
    );
    return file?.path;
  }

  /// 写真ライブラリから [limit] 枚まで選ぶ（やめたら空）。返すのは一時ファイルのパス
  Future<List<String>> pickFromLibrary({required int limit}) async {
    if (limit <= 0) {
      return [];
    }
    final List<XFile> files;
    if (limit == 1) {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: maxSide,
        maxHeight: maxSide,
        imageQuality: quality,
      );
      files = [?file];
    } else {
      files = await _picker.pickMultiImage(
        maxWidth: maxSide,
        maxHeight: maxSide,
        imageQuality: quality,
        limit: limit,
      );
    }
    return [for (final file in files.take(limit)) file.path];
  }
}
