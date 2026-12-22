import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/backup_data.dart';
import 'package:book_manager/providers/backup_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/markdown_export_provider.dart';
import 'package:book_manager/providers/markdown_template_provider.dart';
import 'package:book_manager/screens/markdown_template_screen.dart';
import 'package:book_manager/services/markdown_export_service.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/utils/date_formatter.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('Backup');

/// 設定画面の「データ」セクションの項目（バックアップの書き出し・復元）
class BackupTiles extends HookConsumerWidget {
  const BackupTiles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 書き出し・復元の途中で、もう一度押せないようにする
    final isBusy = useState(false);

    return Column(
      children: [
        Builder(
          builder: (tileContext) => ListTile(
            leading: const Icon(Icons.upload_file_outlined),
            title: const Text(AppStrings.exportBackup),
            subtitle: const Text(AppStrings.exportBackupDescription),
            enabled: !isBusy.value,
            onTap: () => unawaited(_export(tileContext, ref, isBusy)),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.restore_outlined),
          title: const Text(AppStrings.restoreBackup),
          subtitle: const Text(AppStrings.restoreBackupDescription),
          enabled: !isBusy.value,
          onTap: () => unawaited(_restore(context, ref, isBusy)),
        ),
        Builder(
          builder: (tileContext) => ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text(AppStrings.exportMarkdown),
            subtitle: const Text(AppStrings.exportMarkdownDescription),
            enabled: !isBusy.value,
            onTap: () => unawaited(_exportMarkdown(tileContext, ref, isBusy)),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.edit_note_outlined),
          title: const Text(AppStrings.markdownTemplate),
          subtitle: Text(
            ref.watch(markdownTemplateProvider).enabled
                ? AppStrings.markdownTemplateOn
                : AppStrings.markdownTemplateOff,
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => unawaited(
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => const MarkdownTemplateScreen(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _exportMarkdown(
    BuildContext context,
    WidgetRef ref,
    ValueNotifier<bool> isBusy,
  ) async {
    final usesTemplate =
        ref.read(markdownTemplateProvider).activeTemplate != null;
    final format = await showDialog<MarkdownExportFormat>(
      context: context,
      builder: (context) => _MarkdownFormatDialog(usesTemplate: usesTemplate),
    );
    if (format == null || !context.mounted) {
      return;
    }
    // iPad では共有シートを押した項目の位置から出す
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    isBusy.value = true;
    try {
      await ref
          .read(markdownExportControllerProvider)
          .export(format, origin: origin);
    } catch (e, stackTrace) {
      _log.error('Markdown の書き出しに失敗', e, stackTrace);
      if (context.mounted) {
        _showMessage(context, AppStrings.markdownExportFailed, isError: true);
      }
    } finally {
      isBusy.value = false;
    }
  }

  Future<void> _export(
    BuildContext context,
    WidgetRef ref,
    ValueNotifier<bool> isBusy,
  ) async {
    // iPad では共有シートを押した項目の位置から出す
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    isBusy.value = true;
    try {
      await ref.read(backupControllerProvider).exportBackup(origin: origin);
    } catch (e, stackTrace) {
      _log.error('バックアップの書き出しに失敗', e, stackTrace);
      if (context.mounted) {
        _showMessage(context, AppStrings.backupExportFailed, isError: true);
      }
    } finally {
      isBusy.value = false;
    }
  }

  Future<void> _restore(
    BuildContext context,
    WidgetRef ref,
    ValueNotifier<bool> isBusy,
  ) async {
    final controller = ref.read(backupControllerProvider);
    final BackupData? backup;
    try {
      backup = await controller.pickBackup();
    } on BackupFormatException catch (e) {
      _log.warning('バックアップとして読み込めないファイル（${e.error.name}）', e);
      if (context.mounted) {
        _showMessage(context, _formatErrorMessage(e.error), isError: true);
      }
      return;
    } catch (e, stackTrace) {
      _log.error('バックアップファイルの読み込みに失敗', e, stackTrace);
      if (context.mounted) {
        _showMessage(context, AppStrings.backupReadFailed, isError: true);
      }
      return;
    }
    if (backup == null || !context.mounted) {
      return;
    }

    // 消える本の冊数を伝える（読み込めなければ 0 冊と表示する）
    final currentBooks = await ref
        .read(booksProvider.future)
        .then((books) => books.length, onError: (Object _) => 0);
    if (!context.mounted) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) =>
          _RestoreConfirmDialog(backup: backup!, currentBooks: currentBooks),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }

    isBusy.value = true;
    _showMessage(context, AppStrings.restoring);
    try {
      await controller.restore(backup);
      if (context.mounted) {
        _showMessage(
          context,
          AppStrings.restoreCompleted(backup.countOf(DatabaseHelper.tableName)),
        );
      }
    } catch (e, stackTrace) {
      _log.error('バックアップの復元に失敗', e, stackTrace);
      if (context.mounted) {
        _showMessage(context, AppStrings.restoreFailed, isError: true);
      }
    } finally {
      isBusy.value = false;
    }
  }

  static String _formatErrorMessage(BackupFormatError error) {
    return switch (error) {
      BackupFormatError.notJson => AppStrings.backupNotJson,
      BackupFormatError.notBackup => AppStrings.backupNotBackup,
      BackupFormatError.newerVersion => AppStrings.backupNewerVersion,
      BackupFormatError.invalidData => AppStrings.backupInvalidData,
    };
  }

  static void _showMessage(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
        ),
      );
  }
}

/// 復元してよいかを確認するダイアログ（ファイルの中身と、消えるデータを伝える）
class _RestoreConfirmDialog extends StatelessWidget {
  const _RestoreConfirmDialog({
    required this.backup,
    required this.currentBooks,
  });

  final BackupData backup;
  final int currentBooks;

  @override
  Widget build(BuildContext context) {
    final exportedAt = backup.exportedAt.toLocal();
    final time =
        '${formatDate(exportedAt)} '
        '${exportedAt.hour.toString().padLeft(2, '0')}:'
        '${exportedAt.minute.toString().padLeft(2, '0')}';
    final colorScheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: const Text(AppStrings.restoreConfirmTitle),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(AppStrings.restoreConfirmFileInfo(time, backup.appVersion)),
            const SizedBox(height: 8),
            Text(
              AppStrings.restoreConfirmContents(
                books: backup.countOf(DatabaseHelper.tableName),
                memos: backup.countOf(DatabaseHelper.bookMemosTable),
                purchases: backup.countOf(DatabaseHelper.purchaseInfoTable),
                readingLogs: backup.countOf(DatabaseHelper.readingLogsTable),
                tags: backup.countOf(DatabaseHelper.tagsTable),
                images: backup.countOf(DatabaseHelper.memoImagesTable),
                covers: backup.coverImageCount,
                schedules: backup.countOf(DatabaseHelper.readingSchedulesTable),
              ),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(
              AppStrings.restoreConfirmWarning(currentBooks),
              style: TextStyle(color: colorScheme.error),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text(AppStrings.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: colorScheme.error),
          child: const Text(AppStrings.restore),
        ),
      ],
    );
  }
}

/// Markdown の書き出す形を選ぶダイアログ
class _MarkdownFormatDialog extends StatelessWidget {
  const _MarkdownFormatDialog({required this.usesTemplate});

  /// 1冊分を自分のテンプレートで書き出すか
  final bool usesTemplate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text(AppStrings.markdownFormatTitle),
      contentPadding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.auto_awesome_outlined),
              title: const Text(AppStrings.markdownSingleFile),
              subtitle: const Text(AppStrings.markdownSingleFileDescription),
              onTap: () =>
                  Navigator.of(context).pop(MarkdownExportFormat.singleFile),
            ),
            ListTile(
              leading: const Icon(Icons.folder_zip_outlined),
              title: const Text(AppStrings.markdownPerBook),
              subtitle: const Text(AppStrings.markdownPerBookDescription),
              onTap: () =>
                  Navigator.of(context).pop(MarkdownExportFormat.perBookZip),
            ),
            if (usesTemplate)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  AppStrings.markdownUsingCustomTemplate,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                AppStrings.markdownPrivacyNote,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(AppStrings.cancel),
        ),
      ],
    );
  }
}
