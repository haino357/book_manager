import 'dart:convert';
import 'dart:typed_data';

/// バックアップファイルを読み込めなかった理由
enum BackupFormatError {
  /// JSON として読めない
  notJson,

  /// このアプリのバックアップファイルではない
  notBackup,

  /// 新しいバージョンのアプリで書き出されたファイル
  newerVersion,

  /// 中身の形が正しくない
  invalidData,
}

/// バックアップファイルを読み込めなかったときに投げる例外
class BackupFormatException implements Exception {
  const BackupFormatException(this.error, [this.detail]);

  final BackupFormatError error;

  /// 開発者向けの詳細（画面には出さない）
  final String? detail;

  @override
  String toString() =>
      'BackupFormatException($error${detail == null ? '' : ': $detail'})';
}

/// 端末移行用のバックアップ（全てのテーブルの全ての行と、メモの画像・表紙の写真）
///
/// ファイルは ZIP で、`backup.json` と、メモの画像（`memo_images/` の中）・
/// 表紙の写真（`cover_images/` の中）を入れる
/// （画像を付けられるようになる前は JSON のファイルだけだった。そのファイルも読み込める）。
/// `backup.json` は次の形の JSON。テーブルの行は DB の列名・値のまま入れる
/// （日時はミリ秒、真偽値は 0 / 1）。
///
/// ```json
/// {
///   "format": "tsundoku-backup",
///   "formatVersion": 1,
///   "databaseVersion": 10,
///   "appVersion": "1.0.0",
///   "exportedAt": "2026-12-18T03:00:00.000Z",
///   "tables": { "books": [{ "id": "...", "title": "..." }], "tags": [] }
/// }
/// ```
class BackupData {
  const BackupData({
    required this.formatVersion,
    required this.databaseVersion,
    required this.appVersion,
    required this.exportedAt,
    required this.tables,
    this.images = const {},
    this.covers = const {},
  });

  /// JSON の文字列から読み込む
  ///
  /// [maxDatabaseVersion] より新しい DB で書き出されたファイルは読み込まない
  /// （今のアプリが知らない列やテーブルを含むため）。
  /// 読み込めない場合は [BackupFormatException] を投げる。
  factory BackupData.fromJson(
    String source, {
    required int maxDatabaseVersion,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (e) {
      throw BackupFormatException(BackupFormatError.notJson, e.message);
    }
    if (decoded is! Map<String, dynamic> || decoded['format'] != formatName) {
      throw const BackupFormatException(BackupFormatError.notBackup);
    }

    final formatVersion = decoded['formatVersion'];
    final databaseVersion = decoded['databaseVersion'];
    final appVersion = decoded['appVersion'];
    final exportedAt = DateTime.tryParse(
      decoded['exportedAt'] is String ? decoded['exportedAt'] as String : '',
    );
    final tables = decoded['tables'];
    if (formatVersion is! int ||
        databaseVersion is! int ||
        appVersion is! String ||
        exportedAt == null ||
        tables is! Map<String, dynamic>) {
      throw const BackupFormatException(
        BackupFormatError.invalidData,
        'header',
      );
    }
    if (formatVersion > currentFormatVersion ||
        databaseVersion > maxDatabaseVersion) {
      throw BackupFormatException(
        BackupFormatError.newerVersion,
        'format $formatVersion, database $databaseVersion',
      );
    }

    return BackupData(
      formatVersion: formatVersion,
      databaseVersion: databaseVersion,
      appVersion: appVersion,
      exportedAt: exportedAt,
      tables: {
        for (final entry in tables.entries)
          entry.key: _parseRows(entry.key, entry.value),
      },
    );
  }

  /// バックアップファイルであることを示す値
  static const formatName = 'tsundoku-backup';

  /// ファイル形式のバージョン（形を変えたら上げ、古い形も読めるようにする）
  static const currentFormatVersion = 1;

  /// ファイル形式のバージョン
  final int formatVersion;

  /// 書き出したときの DB のスキーマバージョン
  final int databaseVersion;

  /// 書き出したアプリのバージョン
  final String appVersion;

  /// 書き出した日時
  final DateTime exportedAt;

  /// テーブル名ごとの全ての行
  final Map<String, List<Map<String, Object?>>> tables;

  /// メモの画像（ファイル名と中身。JSON には入れず、ZIP に入れる）
  final Map<String, Uint8List> images;

  /// 表紙の写真（ファイル名と中身。JSON には入れず、ZIP に入れる）
  final Map<String, Uint8List> covers;

  /// 画像を加えたバックアップ
  BackupData withImages(
    Map<String, Uint8List> images, {
    Map<String, Uint8List> covers = const {},
  }) {
    return BackupData(
      formatVersion: formatVersion,
      databaseVersion: databaseVersion,
      appVersion: appVersion,
      exportedAt: exportedAt,
      tables: tables,
      images: images,
      covers: covers,
    );
  }

  /// 表紙の写真を付けている本の数
  int get coverImageCount => [
    for (final row in tables['books'] ?? const <Map<String, Object?>>[])
      if (row['cover_image'] != null) row,
  ].length;

  /// テーブルの行数（テーブルがなければ 0）
  int countOf(String table) => tables[table]?.length ?? 0;

  /// JSON の文字列にする（人が読めるよう字下げする）
  String toJson() {
    return const JsonEncoder.withIndent('  ').convert({
      'format': formatName,
      'formatVersion': formatVersion,
      'databaseVersion': databaseVersion,
      'appVersion': appVersion,
      'exportedAt': exportedAt.toUtc().toIso8601String(),
      'tables': tables,
    });
  }

  /// テーブルの行を読み込む（値は null・整数・小数・文字列だけを許す）
  static List<Map<String, Object?>> _parseRows(String table, Object? rows) {
    if (rows is! List<dynamic>) {
      throw BackupFormatException(BackupFormatError.invalidData, table);
    }
    return [
      for (final row in rows)
        if (row is Map<String, dynamic> &&
            row.values.every((v) => v == null || v is num || v is String))
          Map<String, Object?>.of(row)
        else
          throw BackupFormatException(BackupFormatError.invalidData, table),
    ];
  }
}
