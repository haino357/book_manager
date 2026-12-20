import 'package:book_manager/constants/app_strings.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

/// 表紙にする写真を撮る・選び、表紙の比率（2:3）に切り抜く（テストでは差し替える）
///
/// 表紙の表示に十分な大きさ（長い辺 [maxSide] px）の JPEG にして容量を抑える。
class CoverImagePicker {
  CoverImagePicker({ImagePicker? picker, ImageCropper? cropper})
    : _picker = picker ?? ImagePicker(),
      _cropper = cropper ?? ImageCropper();

  /// 切り抜いたあとの長い辺（縦）の大きさ
  static const maxSide = 1000;

  /// 表紙の比率（横 : 縦）
  static const aspectRatio = CropAspectRatio(ratioX: 2, ratioY: 3);

  /// JPEG の画質
  static const quality = 85;

  /// 切り抜く前に縮める大きさ（切り抜いても粗くならない程度）
  static const _pickMaxSide = 2400.0;

  final ImagePicker _picker;
  final ImageCropper _cropper;

  /// カメラで撮って切り抜く（途中でやめたら null）。返すのは一時ファイルのパス
  Future<String?> takePhoto() => _pickAndCrop(ImageSource.camera);

  /// 写真ライブラリから選んで切り抜く（途中でやめたら null）。返すのは一時ファイルのパス
  Future<String?> pickFromLibrary() => _pickAndCrop(ImageSource.gallery);

  Future<String?> _pickAndCrop(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: _pickMaxSide,
      maxHeight: _pickMaxSide,
    );
    if (picked == null) {
      return null;
    }
    final cropped = await _cropper.cropImage(
      sourcePath: picked.path,
      aspectRatio: aspectRatio,
      maxWidth: maxSide * aspectRatio.ratioX ~/ aspectRatio.ratioY,
      maxHeight: maxSide,
      compressQuality: quality,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: AppStrings.cropCover,
          lockAspectRatio: true,
        ),
        IOSUiSettings(
          title: AppStrings.cropCover,
          aspectRatioLockEnabled: true,
          resetAspectRatioEnabled: false,
          aspectRatioPickerButtonHidden: true,
          doneButtonTitle: AppStrings.done,
          cancelButtonTitle: AppStrings.cancel,
        ),
      ],
    );
    return cropped?.path;
  }
}
