import 'dart:io';

import 'package:book_manager/services/cover_image_picker.dart';
import 'package:book_manager/services/image_storage.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// 表紙の写真のファイルを置く場所のプロバイダー
final coverImageStorageProvider = Provider<CoverImageStorage>((ref) {
  return CoverImageStorage();
});

/// 表紙の写真を置くフォルダ（表紙を表示するときに使う）
final coverImageDirectoryProvider = FutureProvider<Directory>((ref) {
  return ref.read(coverImageStorageProvider).directory();
});

/// 表紙にする写真を撮る・選ぶ処理のプロバイダー
final coverImagePickerProvider = Provider<CoverImagePicker>((ref) {
  return CoverImagePicker();
});
