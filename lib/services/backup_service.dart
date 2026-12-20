import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/backup_data.dart';
import 'package:book_manager/services/image_storage.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// 端末移行用のバックアップを作成・復元するサービス
class BackupService {
  BackupService({
    DatabaseHelper? dbHelper,
    MemoImageStorage? imageStorage,
    CoverImageStorage? coverStorage,
  }) : _dbHelper = dbHelper ?? DatabaseHelper(),
       _imageStorage = imageStorage ?? MemoImageStorage(),
       _coverStorage = coverStorage ?? CoverImageStorage();

  final DatabaseHelper _dbHelper;
  final MemoImageStorage _imageStorage;
  final CoverImageStorage _coverStorage;

  /// ZIP の中の JSON のファイル名
  static const jsonEntryName = 'backup.json';

  /// ZIP の中のメモの画像のフォルダ
  static const imagesFolder = 'memo_images';

  /// ZIP の中の表紙の写真のフォルダ
  static const coversFolder = 'cover_images';

  /// 今の全てのデータ（メモの画像・表紙の写真も）からバックアップを作る
  Future<BackupData> createBackup({
    required String appVersion,
    DateTime? now,
  }) async {
    final tables = await _dbHelper.queryAllTablesForBackup();
    final fileNames = {
      for (final row
          in tables[DatabaseHelper.memoImagesTable] ??
              const <Map<String, Object?>>[])
        row['path']! as String,
    };
    final coverNames = {
      for (final row
          in tables[DatabaseHelper.tableName] ?? const <Map<String, Object?>>[])
        if (row['cover_image'] case final String name) name,
    };
    return BackupData(
      formatVersion: BackupData.currentFormatVersion,
      databaseVersion: DatabaseHelper.databaseVersion,
      appVersion: appVersion,
      exportedAt: now ?? DateTime.now(),
      tables: tables,
      images: await _imageStorage.readAll(fileNames),
      covers: await _coverStorage.readAll(coverNames),
    );
  }

  /// バックアップを ZIP（backup.json とメモの画像・表紙の写真）にする
  static Uint8List encode(BackupData backup) {
    final archive = Archive()
      ..addFile(ArchiveFile.string(jsonEntryName, backup.toJson()));
    for (final (folder, files) in [
      (imagesFolder, backup.images),
      (coversFolder, backup.covers),
    ]) {
      for (final MapEntry(key: name, value: bytes) in files.entries) {
        // JPEG は縮まないので、そのまま入れる
        archive.addFile(
          ArchiveFile.noCompress('$folder/$name', bytes.length, bytes),
        );
      }
    }
    return ZipEncoder().encodeBytes(archive);
  }

  /// バックアップファイルの中身を読み込む（読めなければ [BackupFormatException]）
  ///
  /// ZIP（今の形）と JSON（画像を付けられるようになる前の形）のどちらも読める。
  BackupData decode(List<int> bytes) {
    if (!_isZip(bytes)) {
      final String json;
      try {
        json = utf8.decode(bytes);
      } on FormatException catch (e) {
        throw BackupFormatException(BackupFormatError.notJson, e.message);
      }
      return parse(json);
    }

    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } on Object catch (e) {
      throw BackupFormatException(BackupFormatError.notBackup, '$e');
    }
    final jsonFile = archive.findFile(jsonEntryName);
    if (jsonFile == null || !jsonFile.isFile) {
      throw const BackupFormatException(BackupFormatError.notBackup);
    }
    final backup = parse(utf8.decode(jsonFile.content, allowMalformed: true));
    Map<String, Uint8List> filesIn(String folder) => {
      for (final file in archive.files)
        if (file.isFile && p.posix.dirname(file.name) == folder)
          // 「../」などで画像のフォルダの外に書かないよう、ファイル名だけを使う
          p.posix.basename(file.name): file.content,
    };
    return backup.withImages(
      filesIn(imagesFolder),
      covers: filesIn(coversFolder),
    );
  }

  /// JSON の文字列を読み込む（読めなければ [BackupFormatException]）
  BackupData parse(String json) {
    return BackupData.fromJson(
      json,
      maxDatabaseVersion: DatabaseHelper.databaseVersion,
    );
  }

  /// 今の全てのデータをバックアップの内容で置き換える
  ///
  /// データは1つのトランザクションで置き換えるため、失敗したら元のデータのまま残る。
  /// 画像は先に書いておき、データを置き換えたあとで使わなくなった画像を消す。
  Future<void> restore(BackupData backup) async {
    await _imageStorage.writeAll(backup.images);
    await _coverStorage.writeAll(backup.covers);
    await _dbHelper.replaceAllTablesFromBackup(backup.tables);
    await _imageStorage.removeUnused(
      await _dbHelper.queryAllMemoImageFileNames(),
    );
    await _coverStorage.removeUnused(
      await _dbHelper.queryAllCoverImageFileNames(),
    );
  }

  /// バックアップのファイル名（例: tsundoku-backup-20261218-1530.zip）
  static String fileName(DateTime time) {
    String two(int n) => n.toString().padLeft(2, '0');
    return 'tsundoku-backup-${time.year}${two(time.month)}${two(time.day)}'
        '-${two(time.hour)}${two(time.minute)}.zip';
  }

  /// ZIP のファイルか（先頭が「PK\x03\x04」）
  static bool _isZip(List<int> bytes) =>
      bytes.length >= 4 &&
      bytes[0] == 0x50 &&
      bytes[1] == 0x4b &&
      bytes[2] == 0x03 &&
      bytes[3] == 0x04;
}

/// バックアップファイルを端末の外とやり取りする処理（共有シート・ファイル選択）
///
/// テストでは差し替えられるよう、プラットフォームに依存する処理をここにまとめる。
class BackupFileHandler {
  const BackupFileHandler();

  /// バイト列をファイルとして一時フォルダに書き、共有シートで渡す
  ///
  /// [origin] は iPad で共有シートを出す位置（押したボタンの位置）。
  Future<void> shareBytes({
    required String fileName,
    required List<int> bytes,
    required String mimeType,
    Rect? origin,
  }) async {
    final directory = await getTemporaryDirectory();
    final file = File(p.join(directory.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType)],
        sharePositionOrigin: origin,
      ),
    );
  }

  /// バックアップファイル（ZIP、または前の形の JSON）を選んでもらい、中身を返す
  /// （選ばなかったら null）
  Future<Uint8List?> pickBackupFile() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Backup',
          extensions: ['zip', 'json'],
          mimeTypes: ['application/zip', 'application/json'],
          uniformTypeIdentifiers: ['public.zip-archive', 'public.json'],
        ),
      ],
    );
    return await file?.readAsBytes();
  }
}
