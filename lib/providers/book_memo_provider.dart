import 'dart:io';

import 'package:book_manager/models/book_memo.dart';
import 'package:book_manager/repositories/book_memo_repository.dart';
import 'package:book_manager/services/memo_image_picker.dart';
import 'package:book_manager/services/memo_image_storage.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// メモの画像のファイルを置く場所のプロバイダー
final memoImageStorageProvider = Provider<MemoImageStorage>((ref) {
  return MemoImageStorage();
});

/// メモの画像を置くフォルダ（画像を表示するときに使う）
final memoImageDirectoryProvider = FutureProvider<Directory>((ref) {
  return ref.read(memoImageStorageProvider).directory();
});

/// メモに付ける写真を撮る・選ぶ処理のプロバイダー
final memoImagePickerProvider = Provider<MemoImagePicker>((ref) {
  return MemoImagePicker();
});

/// メモリポジトリのプロバイダー
final bookMemoRepositoryProvider = Provider<BookMemoRepository>((ref) {
  return BookMemoRepository(imageStorage: ref.read(memoImageStorageProvider));
});

/// 特定の本のメモ一覧を取得するプロバイダー
final bookMemosProvider = FutureProvider.family<List<BookMemo>, String>((
  ref,
  bookId,
) async {
  final repository = ref.read(bookMemoRepositoryProvider);
  return await repository.getMemosByBookId(bookId);
});
