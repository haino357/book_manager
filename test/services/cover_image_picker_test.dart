import 'package:book_manager/services/cover_image_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

/// 撮る・選ぶ代わりに決めておいたパスを返し、呼ばれ方を記録する
class _FakeImagePicker extends ImagePicker {
  _FakeImagePicker(this.path);

  final String? path;
  final sources = <ImageSource>[];

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    sources.add(source);
    final p = path;
    return p == null ? null : XFile(p);
  }
}

/// 切り抜く代わりに決めておいたパスを返し、渡された値を記録する
class _FakeCropper extends ImageCropper {
  _FakeCropper(this.result);

  final String? result;
  final calls =
      <
        ({
          String sourcePath,
          CropAspectRatio? ratio,
          int? maxWidth,
          int? maxHeight,
        })
      >[];

  @override
  Future<CroppedFile?> cropImage({
    required String sourcePath,
    int? maxWidth,
    int? maxHeight,
    CropAspectRatio? aspectRatio,
    ImageCompressFormat compressFormat = ImageCompressFormat.jpg,
    int compressQuality = 90,
    List<PlatformUiSettings>? uiSettings,
  }) async {
    calls.add((
      sourcePath: sourcePath,
      ratio: aspectRatio,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
    ));
    final r = result;
    return r == null ? null : CroppedFile(r);
  }
}

void main() {
  test('撮った写真を表紙の比率（2:3）・縦 1000px に切り抜き、そのパスを返す', () async {
    final picker = _FakeImagePicker('/tmp/photo.jpg');
    final cropper = _FakeCropper('/tmp/cropped.jpg');

    final path = await CoverImagePicker(
      picker: picker,
      cropper: cropper,
    ).takePhoto();

    expect(path, '/tmp/cropped.jpg');
    expect(picker.sources, [ImageSource.camera]);
    final call = cropper.calls.single;
    expect(call.sourcePath, '/tmp/photo.jpg');
    expect(call.ratio, const CropAspectRatio(ratioX: 2, ratioY: 3));
    expect(call.maxHeight, 1000);
    expect(call.maxWidth, 666);
  });

  test('写真ライブラリから選んだ写真も切り抜く', () async {
    final picker = _FakeImagePicker('/tmp/library.jpg');
    final cropper = _FakeCropper('/tmp/cropped.jpg');

    final path = await CoverImagePicker(
      picker: picker,
      cropper: cropper,
    ).pickFromLibrary();

    expect(path, '/tmp/cropped.jpg');
    expect(picker.sources, [ImageSource.gallery]);
  });

  test('撮るのをやめたら切り抜かずに null を返す', () async {
    final cropper = _FakeCropper('/tmp/cropped.jpg');

    final path = await CoverImagePicker(
      picker: _FakeImagePicker(null),
      cropper: cropper,
    ).takePhoto();

    expect(path, isNull);
    expect(cropper.calls, isEmpty);
  });

  test('切り抜きでキャンセルしたら null を返す', () async {
    final path = await CoverImagePicker(
      picker: _FakeImagePicker('/tmp/photo.jpg'),
      cropper: _FakeCropper(null),
    ).takePhoto();

    expect(path, isNull);
  });
}
