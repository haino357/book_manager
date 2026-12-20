import 'dart:io';
import 'dart:typed_data';

import 'package:book_manager/utils/app_logger.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

const _log = AppLogger('ImageStorage');

/// 画像のファイルを、アプリのフォルダの中の [folder] に置く
///
/// DB にはファイル名だけを持ち、ここでフォルダの場所と組み合わせる
/// （iOS はアプリのフォルダの場所が変わることがあるため）。
class ImageStorage {
  ImageStorage({
    required this.folder,
    Future<Directory> Function()? baseDirectory,
  }) : _baseDirectory = baseDirectory ?? getApplicationDocumentsDirectory;

  /// 画像を置くフォルダの名前
  final String folder;

  final Future<Directory> Function() _baseDirectory;
  Directory? _directory;

  /// 写したが、まだメモ・本に付けていないファイル（片付けで消さないため）
  final _pending = <String>{};

  /// 画像を置くフォルダ（無ければ作る）
  Future<Directory> directory() async {
    final existing = _directory;
    if (existing != null) {
      return existing;
    }
    final base = await _baseDirectory();
    final created = await Directory(p.join(base.path, folder))
        .create(recursive: true);
    return _directory = created;
  }

  /// ファイル名からファイルを作る（ファイルが無いこともある）
  Future<File> fileOf(String fileName) async {
    return File(p.join((await directory()).path, p.basename(fileName)));
  }

  /// 選んだ・撮った画像をフォルダに写し、付けたファイル名を返す
  Future<String> save(String sourcePath) async {
    final extension = p.extension(sourcePath).toLowerCase();
    final fileName =
        '${const Uuid().v4()}${extension.isEmpty ? '.jpg' : extension}';
    await File(sourcePath).copy((await fileOf(fileName)).path);
    _pending.add(fileName);
    return fileName;
  }

  /// メモ・本に付けたファイルを、片付けの対象に戻す
  void markAttached(Iterable<String> fileNames) {
    _pending.removeAll(fileNames);
  }

  /// バイト列をそのファイル名で書く（バックアップからの復元）
  Future<void> writeAll(Map<String, Uint8List> files) async {
    for (final MapEntry(key: name, value: bytes) in files.entries) {
      await (await fileOf(name)).writeAsBytes(bytes, flush: true);
    }
  }

  /// ファイルの中身を読む（無いファイルは飛ばす。バックアップ・書き出し用）
  Future<Map<String, Uint8List>> readAll(Iterable<String> fileNames) async {
    final result = <String, Uint8List>{};
    for (final name in fileNames) {
      final file = await fileOf(name);
      if (await file.exists()) {
        result[p.basename(name)] = await file.readAsBytes();
      } else {
        _log.warning('画像のファイルがありません（$folder）');
      }
    }
    return result;
  }

  /// [used] に無いファイルを消す（メモ・本を消した、画像を外した、復元したあと）
  ///
  /// 写したばかりでまだメモ・本に付けていないファイルは消さない。
  Future<void> removeUnused(Set<String> used) async {
    final dir = await directory();
    await for (final entity in dir.list()) {
      final name = p.basename(entity.path);
      if (entity is File && !used.contains(name) && !_pending.contains(name)) {
        try {
          await entity.delete();
        } on FileSystemException catch (e) {
          _log.warning('使わなくなった画像を消せませんでした', e);
        }
      }
    }
  }
}

/// メモの画像のファイル（memo_images/）
class MemoImageStorage extends ImageStorage {
  MemoImageStorage({super.baseDirectory}) : super(folder: folderName);

  /// 画像を置くフォルダの名前
  static const folderName = 'memo_images';
}

/// 撮った・選んだ表紙の写真のファイル（cover_images/）
class CoverImageStorage extends ImageStorage {
  CoverImageStorage({super.baseDirectory}) : super(folder: folderName);

  /// 画像を置くフォルダの名前
  static const folderName = 'cover_images';
}
