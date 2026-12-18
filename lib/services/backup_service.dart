import 'dart:convert';
import 'dart:io';

import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/backup_data.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// 端末移行用のバックアップを作成・復元するサービス
class BackupService {
  BackupService({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper();

  final DatabaseHelper _dbHelper;

  /// 今の全てのデータからバックアップを作る
  Future<BackupData> createBackup({
    required String appVersion,
    DateTime? now,
  }) async {
    return BackupData(
      formatVersion: BackupData.currentFormatVersion,
      databaseVersion: DatabaseHelper.databaseVersion,
      appVersion: appVersion,
      exportedAt: now ?? DateTime.now(),
      tables: await _dbHelper.queryAllTablesForBackup(),
    );
  }

  /// バックアップファイルの中身を読み込む（読めなければ [BackupFormatException]）
  BackupData parse(String json) {
    return BackupData.fromJson(
      json,
      maxDatabaseVersion: DatabaseHelper.databaseVersion,
    );
  }

  /// 今の全てのデータをバックアップの内容で置き換える
  ///
  /// 失敗したら元のデータのまま残る（1つのトランザクションで実行するため）。
  Future<void> restore(BackupData backup) async {
    await _dbHelper.replaceAllTablesFromBackup(backup.tables);
  }

  /// バックアップのファイル名（例: tsundoku-backup-20261218-1530.json）
  static String fileName(DateTime time) {
    String two(int n) => n.toString().padLeft(2, '0');
    return 'tsundoku-backup-${time.year}${two(time.month)}${two(time.day)}'
        '-${two(time.hour)}${two(time.minute)}.json';
  }
}

/// バックアップファイルを端末の外とやり取りする処理（共有シート・ファイル選択）
///
/// テストでは差し替えられるよう、プラットフォームに依存する処理をここにまとめる。
class BackupFileHandler {
  const BackupFileHandler();

  /// ファイルを一時フォルダに書き、共有シートで渡す
  ///
  /// [origin] は iPad で共有シートを出す位置（押したボタンの位置）。
  Future<void> share({
    required String fileName,
    required String content,
    Rect? origin,
  }) async {
    await shareBytes(
      fileName: fileName,
      bytes: utf8.encode(content),
      mimeType: 'application/json',
      origin: origin,
    );
  }

  /// バイト列をファイルとして一時フォルダに書き、共有シートで渡す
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

  /// JSON ファイルを選んでもらい、中身を返す（選ばなかったら null）
  Future<String?> pickJson() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'JSON',
          extensions: ['json'],
          mimeTypes: ['application/json'],
          uniformTypeIdentifiers: ['public.json'],
        ),
      ],
    );
    return await file?.readAsString();
  }
}
