import 'package:book_manager/models/backup_data.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/package_info_provider.dart';
import 'package:book_manager/providers/purchase_info_provider.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/providers/statistics_provider.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/services/backup_service.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// バックアップサービスのプロバイダー
final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService();
});

/// バックアップファイルのやり取り（共有シート・ファイル選択）のプロバイダー
final backupFileHandlerProvider = Provider<BackupFileHandler>((ref) {
  return const BackupFileHandler();
});

/// バックアップの書き出し・読み込み・復元をまとめるコントローラー
final backupControllerProvider = Provider<BackupController>(
  BackupController.new,
);

/// バックアップの書き出し・読み込み・復元をまとめるコントローラー
class BackupController {
  BackupController(this._ref);

  final Ref _ref;

  /// 今の全てのデータを書き出し、共有シートで渡す
  Future<void> exportBackup({Rect? origin}) async {
    final packageInfo = await _ref.read(packageInfoProvider.future);
    final now = DateTime.now();
    final backup = await _ref
        .read(backupServiceProvider)
        .createBackup(appVersion: packageInfo.version, now: now);
    await _ref
        .read(backupFileHandlerProvider)
        .share(
          fileName: BackupService.fileName(now),
          content: backup.toJson(),
          origin: origin,
        );
  }

  /// バックアップファイルを選んで読み込む（選ばなかったら null）
  ///
  /// 読み込めないファイルなら [BackupFormatException] を投げる。
  Future<BackupData?> pickBackup() async {
    final json = await _ref.read(backupFileHandlerProvider).pickJson();
    if (json == null) {
      return null;
    }
    return _ref.read(backupServiceProvider).parse(json);
  }

  /// 今の全てのデータをバックアップの内容で置き換え、画面のデータを読み込み直す
  Future<void> restore(BackupData backup) async {
    await _ref.read(backupServiceProvider).restore(backup);
    // 復元前のタグで絞り込んでいると、該当する本が無くなることがあるため解除する
    _ref.read(selectedTagFilterProvider.notifier).state = null;
    _ref
      ..invalidate(booksProvider)
      ..invalidate(bookByIdProvider)
      ..invalidate(readingHistoriesProvider)
      ..invalidate(completionDatesProvider)
      ..invalidate(bookMemosProvider)
      ..invalidate(purchaseInfosProvider)
      ..invalidate(tagsProvider)
      ..invalidate(bookTagsProvider)
      ..invalidate(tagIdsByBookProvider)
      ..invalidate(monthlyReadingLogsProvider)
      ..invalidate(readingStreakProvider);
  }
}
