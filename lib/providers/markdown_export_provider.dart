import 'dart:typed_data';

import 'package:book_manager/providers/backup_provider.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:book_manager/providers/markdown_template_provider.dart';
import 'package:book_manager/services/markdown_export_service.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Markdown の書き出しサービスのプロバイダー
final markdownExportServiceProvider = Provider<MarkdownExportService>((ref) {
  return MarkdownExportService();
});

/// Markdown の書き出しをまとめるコントローラーのプロバイダー
final markdownExportControllerProvider = Provider<MarkdownExportController>(
  MarkdownExportController.new,
);

/// Markdown の書き出しをまとめるコントローラー
class MarkdownExportController {
  MarkdownExportController(this._ref);

  final Ref _ref;

  /// 全ての本を Markdown にし、共有シートで渡す
  Future<void> export(MarkdownExportFormat format, {Rect? origin}) async {
    final service = _ref.read(markdownExportServiceProvider);
    final entries = await service.loadEntries();
    // 1冊1ファイルの ZIP には、メモの写真も入れる
    final images = format == MarkdownExportFormat.perBookZip
        ? await _ref
              .read(memoImageStorageProvider)
              .readAll(MarkdownExportService.imageFileNames(entries))
        : const <String, Uint8List>{};
    final file = service.buildFile(
      entries,
      format,
      now: DateTime.now(),
      template: _ref.read(markdownTemplateProvider).activeTemplate,
      images: images,
    );
    await _ref
        .read(backupFileHandlerProvider)
        .shareBytes(
          fileName: file.fileName,
          bytes: file.bytes,
          mimeType: file.mimeType,
          origin: origin,
        );
  }
}
