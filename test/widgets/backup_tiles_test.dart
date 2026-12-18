import 'package:book_manager/models/backup_data.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/backup_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/package_info_provider.dart';
import 'package:book_manager/services/backup_service.dart';
import 'package:book_manager/widgets/backup_tiles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// 共有したファイルを記録し、選ぶファイルの中身を決めておけるハンドラー
class _FakeFileHandler extends BackupFileHandler {
  _FakeFileHandler({this.picked});

  /// ファイル選択で返す中身（null は選ばなかった）
  final String? picked;
  final shared = <({String fileName, String content})>[];

  @override
  Future<void> share({
    required String fileName,
    required String content,
    Rect? origin,
  }) async {
    shared.add((fileName: fileName, content: content));
  }

  @override
  Future<String?> pickJson() async => picked;
}

/// DB に触れず、作るバックアップと復元した内容を記録するサービス
class _FakeBackupService extends BackupService {
  _FakeBackupService({this.failRestore = false});

  final bool failRestore;
  final restored = <BackupData>[];

  @override
  Future<BackupData> createBackup({
    required String appVersion,
    DateTime? now,
  }) async {
    return _backup(appVersion: appVersion);
  }

  @override
  Future<void> restore(BackupData backup) async {
    if (failRestore) {
      throw Exception('restore failed');
    }
    restored.add(backup);
  }
}

class _FakeBooksNotifier extends BooksNotifier {
  @override
  Future<List<Book>> build() async => [
    for (final id in ['1', '2', '3'])
      Book(
        id: id,
        title: id,
        author: '',
        status: ReadingStatus.tsundoku,
        createdAt: DateTime(2026),
      ),
  ];
}

BackupData _backup({String appVersion = '1.0.0', int databaseVersion = 10}) {
  return BackupData(
    formatVersion: 1,
    databaseVersion: databaseVersion,
    appVersion: appVersion,
    exportedAt: DateTime(2026, 12, 1, 9, 5),
    tables: {
      'books': [
        {'id': 'a', 'title': 'こころ', 'status': 2, 'created_at': 0},
        {'id': 'b', 'title': '三四郎', 'status': 3, 'created_at': 0},
      ],
      'book_memos': [
        {
          'id': 1,
          'book_id': 'a',
          'content': 'メモ',
          'created_at': 0,
          'updated_at': 0,
        },
      ],
      'tags': [
        {'id': 1, 'name': '小説', 'created_at': 0},
      ],
    },
  );
}

Future<void> _pump(
  WidgetTester tester, {
  required _FakeFileHandler handler,
  required _FakeBackupService service,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        backupFileHandlerProvider.overrideWithValue(handler),
        backupServiceProvider.overrideWithValue(service),
        booksProvider.overrideWith(_FakeBooksNotifier.new),
        packageInfoProvider.overrideWith(
          (ref) async => PackageInfo(
            appName: 'Tsundoku',
            packageName: 'p',
            version: '1.2.3',
            buildNumber: '1',
          ),
        ),
      ],
      child: const MaterialApp(home: Scaffold(body: BackupTiles())),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('書き出すと、日時入りのファイル名で共有シートに渡す', (WidgetTester tester) async {
    final handler = _FakeFileHandler();
    await _pump(tester, handler: handler, service: _FakeBackupService());

    await tester.tap(find.text('バックアップを書き出す'));
    await tester.pumpAndSettle();

    final shared = handler.shared.single;
    expect(
      shared.fileName,
      matches(RegExp(r'^tsundoku-backup-\d{8}-\d{4}\.json$')),
    );
    final backup = BackupData.fromJson(shared.content, maxDatabaseVersion: 10);
    expect(backup.appVersion, '1.2.3');
  });

  testWidgets('復元前にファイルの中身と、今のデータが消えることを伝え、復元する', (WidgetTester tester) async {
    final service = _FakeBackupService();
    await _pump(
      tester,
      handler: _FakeFileHandler(picked: _backup().toJson()),
      service: service,
    );

    await tester.tap(find.text('バックアップから復元'));
    await tester.pumpAndSettle();

    expect(find.text('バックアップから復元しますか？'), findsOneWidget);
    expect(find.textContaining('2026/12/01 09:05'), findsOneWidget);
    expect(
      find.textContaining('本 2冊・メモ 1件・購入情報 0件・読書記録 0件・タグ 1個'),
      findsOneWidget,
    );
    expect(find.textContaining('今のデータ（本 3冊'), findsOneWidget);

    await tester.tap(find.text('復元する'));
    await tester.pumpAndSettle();

    expect(service.restored, hasLength(1));
    expect(find.text('復元しました（本 2冊）'), findsOneWidget);
  });

  testWidgets('確認でキャンセルしたら復元しない', (WidgetTester tester) async {
    final service = _FakeBackupService();
    await _pump(
      tester,
      handler: _FakeFileHandler(picked: _backup().toJson()),
      service: service,
    );

    await tester.tap(find.text('バックアップから復元'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();

    expect(service.restored, isEmpty);
  });

  testWidgets('ファイルを選ばなかったら何もしない', (WidgetTester tester) async {
    final service = _FakeBackupService();
    await _pump(tester, handler: _FakeFileHandler(), service: service);

    await tester.tap(find.text('バックアップから復元'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('読み込めないファイルは理由を伝え、確認を出さない', (WidgetTester tester) async {
    final cases = {
      '{"books": []}': 'このアプリのバックアップファイルではありません',
      'abc': 'ファイルを読み込めませんでした。書き出したバックアップファイル（.json）を選んでください',
      _backup(databaseVersion: 99).toJson():
          '新しいバージョンのアプリで書き出されたファイルです。アプリを更新してから復元してください',
    };
    for (final MapEntry(key: json, value: message) in cases.entries) {
      await _pump(
        tester,
        handler: _FakeFileHandler(picked: json),
        service: _FakeBackupService(),
      );

      await tester.tap(find.text('バックアップから復元'));
      await tester.pumpAndSettle();

      expect(find.text(message), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
    }
  });

  testWidgets('復元に失敗したら、データが元のまま残っていることを伝える', (WidgetTester tester) async {
    await _pump(
      tester,
      handler: _FakeFileHandler(picked: _backup().toJson()),
      service: _FakeBackupService(failRestore: true),
    );

    await tester.tap(find.text('バックアップから復元'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('復元する'));
    await tester.pumpAndSettle();

    expect(find.text('復元できませんでした。データは復元前のまま残っています'), findsOneWidget);
  });
}
