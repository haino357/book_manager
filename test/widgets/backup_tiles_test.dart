import 'dart:convert';
import 'dart:typed_data';

import 'package:book_manager/models/backup_data.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/backup_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/markdown_export_provider.dart';
import 'package:book_manager/providers/package_info_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/services/backup_service.dart';
import 'package:book_manager/services/markdown_export_service.dart';
import 'package:book_manager/widgets/backup_tiles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 共有したファイルを記録し、選ぶファイルの中身を決めておけるハンドラー
class _FakeFileHandler extends BackupFileHandler {
  _FakeFileHandler({this.picked, this.pickedBytes});

  /// ファイル選択で返す中身（前の形の JSON の文字列。null は選ばなかった）
  final String? picked;

  /// ファイル選択で返す中身（ZIP などのバイト列。picked より優先）
  final Uint8List? pickedBytes;
  final sharedBytes =
      <({String fileName, String mimeType, String text, List<int> bytes})>[];

  @override
  Future<void> shareBytes({
    required String fileName,
    required List<int> bytes,
    required String mimeType,
    Rect? origin,
  }) async {
    sharedBytes.add((
      fileName: fileName,
      mimeType: mimeType,
      // ZIP は中身を確かめないため、文字として読めるときだけ記録する
      text: mimeType == 'text/markdown' ? utf8.decode(bytes) : '',
      bytes: bytes,
    ));
  }

  @override
  Future<Uint8List?> pickBackupFile() async =>
      pickedBytes ?? (picked == null ? null : utf8.encode(picked!));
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

/// DB に触れず、決まった本を返す Markdown の書き出しサービス
class _FakeMarkdownService extends MarkdownExportService {
  _FakeMarkdownService({this.fail = false});

  final bool fail;

  @override
  Future<List<MarkdownBookEntry>> loadEntries() async {
    if (fail) {
      throw Exception('load failed');
    }
    return [
      MarkdownBookEntry(
        book: Book(
          id: 'a',
          title: 'こころ',
          author: '夏目漱石',
          status: ReadingStatus.completed,
          createdAt: DateTime(2026),
        ),
      ),
    ];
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
  _FakeMarkdownService? markdownService,
  Map<String, Object> preferences = const {},
}) async {
  SharedPreferences.setMockInitialValues(preferences);
  final sharedPreferences = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        backupFileHandlerProvider.overrideWithValue(handler),
        backupServiceProvider.overrideWithValue(service),
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
        markdownExportServiceProvider.overrideWithValue(
          markdownService ?? _FakeMarkdownService(),
        ),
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

    final shared = handler.sharedBytes.single;
    expect(
      shared.fileName,
      matches(RegExp(r'^tsundoku-backup-\d{8}-\d{4}\.zip$')),
    );
    expect(shared.mimeType, 'application/zip');
    final backup = BackupService().decode(shared.bytes);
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

  testWidgets('ZIP のバックアップを選ぶと、メモ・表紙の写真の枚数も確認に出して復元する', (
    WidgetTester tester,
  ) async {
    final base = _backup();
    final withImages = BackupData(
      formatVersion: base.formatVersion,
      databaseVersion: base.databaseVersion,
      appVersion: base.appVersion,
      exportedAt: base.exportedAt,
      tables: {
        ...base.tables,
        'books': [
          {
            'id': 'a',
            'title': 'こころ',
            'status': 2,
            'created_at': 0,
            'cover_image': 'cover.jpg',
          },
          {'id': 'b', 'title': '三四郎', 'status': 3, 'created_at': 0},
        ],
        'memo_images': [
          for (final (i, name) in ['a.jpg', 'b.jpg'].indexed)
            {
              'id': i + 1,
              'memo_id': 1,
              'path': name,
              'sort_order': i,
              'created_at': 0,
            },
        ],
      },
      images: {
        'a.jpg': Uint8List.fromList([1]),
        'b.jpg': Uint8List.fromList([2]),
      },
      covers: {
        'cover.jpg': Uint8List.fromList([3]),
      },
    );
    final service = _FakeBackupService();
    await _pump(
      tester,
      handler: _FakeFileHandler(pickedBytes: BackupService.encode(withImages)),
      service: service,
    );

    await tester.tap(find.text('バックアップから復元'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('本 2冊・メモ 1件・購入情報 0件・読書記録 0件・タグ 1個・メモの写真 2枚・表紙の写真 1枚'),
      findsOneWidget,
    );
    await tester.tap(find.text('復元する'));
    await tester.pumpAndSettle();

    expect(service.restored.single.images.keys, ['a.jpg', 'b.jpg']);
    expect(service.restored.single.covers.keys, ['cover.jpg']);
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
      'abc': 'ファイルを読み込めませんでした。書き出したバックアップファイル（.zip または .json）を選んでください',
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

  group('Markdown の書き出し', () {
    testWidgets('形を選ぶと、その形のファイルを共有シートに渡す', (WidgetTester tester) async {
      final handler = _FakeFileHandler();
      await _pump(tester, handler: handler, service: _FakeBackupService());

      await tester.tap(find.text('Markdown で書き出す'));
      await tester.pumpAndSettle();
      expect(find.text('書き出す形を選んでください'), findsOneWidget);
      expect(find.textContaining('メモも入ります'), findsOneWidget);

      await tester.tap(find.text('1つのファイルにまとめる'));
      await tester.pumpAndSettle();

      final single = handler.sharedBytes.single;
      expect(
        single.fileName,
        matches(RegExp(r'^tsundoku-books-\d{8}-\d{4}\.md$')),
      );
      expect(single.mimeType, 'text/markdown');

      await tester.tap(find.text('Markdown で書き出す'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1冊ずつのファイル（ZIP）'));
      await tester.pumpAndSettle();

      expect(handler.sharedBytes.last.fileName, endsWith('.zip'));
      expect(handler.sharedBytes.last.mimeType, 'application/zip');
    });

    testWidgets('キャンセルしたら何も書き出さない', (WidgetTester tester) async {
      final handler = _FakeFileHandler();
      await _pump(tester, handler: handler, service: _FakeBackupService());

      await tester.tap(find.text('Markdown で書き出す'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('キャンセル'));
      await tester.pumpAndSettle();

      expect(handler.sharedBytes, isEmpty);
    });

    testWidgets('書き出せなかったらその旨を表示する', (WidgetTester tester) async {
      final handler = _FakeFileHandler();
      await _pump(
        tester,
        handler: handler,
        service: _FakeBackupService(),
        markdownService: _FakeMarkdownService(fail: true),
      );

      await tester.tap(find.text('Markdown で書き出す'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1つのファイルにまとめる'));
      await tester.pumpAndSettle();

      expect(find.text('Markdown を書き出せませんでした'), findsOneWidget);
      expect(handler.sharedBytes, isEmpty);
    });
  });

  group('自分のテンプレート', () {
    testWidgets('オンなら、書き出しの画面でそのことを伝え、テンプレートで書き出す', (
      WidgetTester tester,
    ) async {
      final handler = _FakeFileHandler();
      await _pump(
        tester,
        handler: handler,
        service: _FakeBackupService(),
        preferences: {
          'markdown_template_enabled': true,
          'markdown_template': '## {{title}} / {{author}}',
        },
      );
      expect(find.text('自分のテンプレートを使う'), findsOneWidget);

      await tester.tap(find.text('Markdown で書き出す'));
      await tester.pumpAndSettle();
      expect(find.text('1冊分は自分のテンプレートで書き出します'), findsOneWidget);
      await tester.tap(find.text('1つのファイルにまとめる'));
      await tester.pumpAndSettle();

      expect(handler.sharedBytes.single.text, contains('## こころ / 夏目漱石'));
    });

    testWidgets('オフなら標準の形で書き出す', (WidgetTester tester) async {
      final handler = _FakeFileHandler();
      await _pump(
        tester,
        handler: handler,
        service: _FakeBackupService(),
        preferences: {
          'markdown_template_enabled': false,
          'markdown_template': '## {{title}} / {{author}}',
        },
      );
      expect(find.text('標準の形で書き出す'), findsOneWidget);

      await tester.tap(find.text('Markdown で書き出す'));
      await tester.pumpAndSettle();
      expect(find.text('1冊分は自分のテンプレートで書き出します'), findsNothing);
      await tester.tap(find.text('1つのファイルにまとめる'));
      await tester.pumpAndSettle();

      final text = handler.sharedBytes.single.text;
      expect(text, contains('- 著者: 夏目漱石'));
      expect(text, isNot(contains('## こころ / 夏目漱石')));
    });
  });
}
