import 'dart:convert';

import 'package:book_manager/models/backup_data.dart';
import 'package:flutter_test/flutter_test.dart';

BackupData _backup() {
  return BackupData(
    formatVersion: 1,
    databaseVersion: 10,
    appVersion: '1.0.0',
    exportedAt: DateTime.utc(2026, 12, 18, 3),
    tables: {
      'books': [
        {'id': 'b1', 'title': 'こころ', 'price': null, 'is_favorite': 1},
      ],
      'tags': [],
    },
  );
}

Map<String, dynamic> _json() =>
    jsonDecode(_backup().toJson()) as Map<String, dynamic>;

Matcher _throwsError(BackupFormatError error) {
  return throwsA(
    isA<BackupFormatException>().having((e) => e.error, 'error', error),
  );
}

void main() {
  test('JSON にして読み込むと同じ内容に戻る', () {
    final restored = BackupData.fromJson(
      _backup().toJson(),
      maxDatabaseVersion: 10,
    );

    expect(restored.formatVersion, 1);
    expect(restored.databaseVersion, 10);
    expect(restored.appVersion, '1.0.0');
    expect(restored.exportedAt, DateTime.utc(2026, 12, 18, 3));
    expect(restored.tables, _backup().tables);
    expect(restored.countOf('books'), 1);
    expect(restored.countOf('tags'), 0);
    expect(restored.countOf('book_memos'), 0);
  });

  test('ファイルの先頭に形式名と各バージョンを書く', () {
    final json = _json();

    expect(json['format'], 'tsundoku-backup');
    expect(json['formatVersion'], 1);
    expect(json['databaseVersion'], 10);
    expect(json['exportedAt'], '2026-12-18T03:00:00.000Z');
  });

  test('古い DB のバージョンで書き出したファイルは読み込める', () {
    final json = _json()..['databaseVersion'] = 9;

    final backup = BackupData.fromJson(
      jsonEncode(json),
      maxDatabaseVersion: 10,
    );

    expect(backup.databaseVersion, 9);
  });

  test('JSON でなければ notJson', () {
    expect(
      () => BackupData.fromJson('本のリスト', maxDatabaseVersion: 10),
      _throwsError(BackupFormatError.notJson),
    );
  });

  test('このアプリのバックアップでなければ notBackup', () {
    expect(
      () => BackupData.fromJson('{"books": []}', maxDatabaseVersion: 10),
      _throwsError(BackupFormatError.notBackup),
    );
    expect(
      () => BackupData.fromJson('[1, 2]', maxDatabaseVersion: 10),
      _throwsError(BackupFormatError.notBackup),
    );
  });

  test('今のアプリより新しい DB・ファイル形式なら newerVersion', () {
    expect(
      () => BackupData.fromJson(_backup().toJson(), maxDatabaseVersion: 9),
      _throwsError(BackupFormatError.newerVersion),
    );
    final json = _json()..['formatVersion'] = 2;
    expect(
      () => BackupData.fromJson(jsonEncode(json), maxDatabaseVersion: 10),
      _throwsError(BackupFormatError.newerVersion),
    );
  });

  test('先頭の項目やテーブルの形がおかしければ invalidData', () {
    final cases = <Map<String, dynamic>>[
      _json()..remove('exportedAt'),
      _json()..['exportedAt'] = '昨日',
      _json()..['tables'] = [],
      _json()..['tables'] = {'books': 'こころ'},
      _json()
        ..['tables'] = {
          'books': [
            {'id': 'b1', 'is_favorite': true},
          ],
        },
      _json()
        ..['tables'] = {
          'books': [
            {
              'id': 'b1',
              'title': {'ja': 'こころ'},
            },
          ],
        },
    ];
    for (final json in cases) {
      expect(
        () => BackupData.fromJson(jsonEncode(json), maxDatabaseVersion: 10),
        _throwsError(BackupFormatError.invalidData),
        reason: jsonEncode(json),
      );
    }
  });
}
