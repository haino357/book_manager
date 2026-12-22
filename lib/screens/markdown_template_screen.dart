import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/book_memo.dart';
import 'package:book_manager/models/tag.dart';
import 'package:book_manager/providers/markdown_export_provider.dart';
import 'package:book_manager/providers/markdown_template_provider.dart';
import 'package:book_manager/services/markdown_export_service.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/utils/markdown_template.dart';
import 'package:book_manager/widgets/readable_width.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('MarkdownTemplate');

/// 等幅のフォント（iOS は Menlo、Android は monospace）
const _monospace = TextStyle(
  fontFamily: 'Menlo',
  fontFamilyFallback: ['Courier', 'monospace'],
);

/// Markdown の書き出しに使う、自分のテンプレートを編集する画面
class MarkdownTemplateScreen extends HookConsumerWidget {
  const MarkdownTemplateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(markdownTemplateProvider);
    final controller = useTextEditingController(text: saved.template);
    final enabled = useState(saved.enabled);
    // 入力のたびに、書き方の誤りを確かめ直す
    useListenable(controller);

    final template = controller.text;
    final error = _validate(template, enabled: enabled.value);
    final unknown = _unknownFields(template);
    final isDirty =
        template != saved.template || enabled.value != saved.enabled;
    final theme = Theme.of(context);

    return PopScope(
      canPop: !isDirty,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) {
          return;
        }
        final discard = await _confirm(
          context,
          title: AppStrings.markdownTemplateDiscardTitle,
          message: AppStrings.markdownTemplateDiscardMessage,
          action: AppStrings.markdownTemplateDiscard,
        );
        if (discard && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text(AppStrings.markdownTemplate),
          actions: [
            TextButton(
              onPressed: error == null && isDirty
                  ? () =>
                        unawaited(_save(context, ref, enabled.value, template))
                  : null,
              child: const Text(AppStrings.save),
            ),
          ],
        ),
        body: ReadableWidth(
          builder: (context, margin) => ListView(
            padding: margin + const EdgeInsets.only(bottom: 24),
            children: [
              SwitchListTile(
                title: const Text(AppStrings.markdownTemplateUse),
                subtitle: const Text(AppStrings.markdownTemplateUseDescription),
                value: enabled.value,
                onChanged: (value) => enabled.value = value,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: controller,
                  // 長いテンプレートでも下のボタンが見えるよう、高さに上限を付ける
                  minLines: 10,
                  maxLines: 18,
                  keyboardType: TextInputType.multiline,
                  style: _monospace.copyWith(fontSize: 13),
                  decoration: InputDecoration(
                    labelText: AppStrings.markdownTemplateLabel,
                    hintText: AppStrings.markdownTemplateHint,
                    alignLabelWithHint: true,
                    border: const OutlineInputBorder(),
                    errorText: error,
                    errorMaxLines: 3,
                    helperText: unknown.isEmpty
                        ? null
                        : AppStrings.markdownTemplateUnknownFields(
                            unknown.join('、'),
                          ),
                    helperMaxLines: 3,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () =>
                          unawaited(_insertDefault(context, controller)),
                      icon: const Icon(Icons.restart_alt),
                      label: const Text(
                        AppStrings.markdownTemplateInsertDefault,
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: error == null && template.trim().isNotEmpty
                          ? () =>
                                unawaited(_showPreview(context, ref, template))
                          : null,
                      icon: const Icon(Icons.visibility_outlined),
                      label: const Text(AppStrings.markdownTemplatePreview),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Text(
                  AppStrings.markdownTemplateSyntaxHelp,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              _FieldList(onInsert: (text) => _insertAtCursor(controller, text)),
            ],
          ),
        ),
      ),
    );
  }

  /// 書き方の誤りを、画面に出す文言にする（誤りが無ければ null）
  static String? _validate(String template, {required bool enabled}) {
    if (template.trim().isEmpty) {
      return enabled ? AppStrings.markdownTemplateEmpty : null;
    }
    try {
      MarkdownTemplate.parse(template);
      return null;
    } on MarkdownTemplateException catch (e) {
      final name = e.name ?? '';
      return switch (e.kind) {
        MarkdownTemplateErrorKind.unclosedTag =>
          AppStrings.markdownTemplateUnclosedTag(e.line),
        MarkdownTemplateErrorKind.emptyName =>
          AppStrings.markdownTemplateEmptyName(e.line),
        MarkdownTemplateErrorKind.unclosedSection =>
          AppStrings.markdownTemplateUnclosedSection(e.line, name),
        MarkdownTemplateErrorKind.unexpectedClose =>
          AppStrings.markdownTemplateUnexpectedClose(e.line, name),
      };
    }
  }

  /// テンプレートで使っている、使えない項目名
  static List<String> _unknownFields(String template) {
    try {
      return MarkdownTemplate.parse(template).variableNames
          .where((name) => !MarkdownTemplateFields.names.contains(name))
          .toList();
    } on MarkdownTemplateException {
      return const [];
    }
  }

  static void _insertAtCursor(TextEditingController controller, String text) {
    final value = controller.value;
    final selection = value.selection;
    final start = selection.isValid ? selection.start : value.text.length;
    final end = selection.isValid ? selection.end : value.text.length;
    controller.value = TextEditingValue(
      text: value.text.replaceRange(start, end, text),
      selection: TextSelection.collapsed(offset: start + text.length),
    );
  }

  static Future<void> _insertDefault(
    BuildContext context,
    TextEditingController controller,
  ) async {
    if (controller.text.trim().isNotEmpty) {
      final replace = await _confirm(
        context,
        title: AppStrings.markdownTemplateInsertDefault,
        message: AppStrings.markdownTemplateInsertDefaultConfirm,
        action: AppStrings.markdownTemplateReplace,
      );
      if (!replace) {
        return;
      }
    }
    controller.text = MarkdownExportService.defaultTemplate;
  }

  static Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
    String template,
  ) async {
    await ref
        .read(markdownTemplateProvider.notifier)
        .save(enabled: enabled, template: template);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text(AppStrings.markdownTemplateSaved)),
        );
    }
  }

  /// 登録した最初の本（無ければ見本の本）で、テンプレートの結果を見せる
  static Future<void> _showPreview(
    BuildContext context,
    WidgetRef ref,
    String template,
  ) async {
    final entries = await ref
        .read(markdownExportServiceProvider)
        .loadEntries()
        .catchError((Object e, StackTrace stackTrace) {
          _log.warning('プレビュー用の本の読み込みに失敗', e, stackTrace);
          return <MarkdownBookEntry>[];
        });
    final entry = entries.isNotEmpty ? entries.first : _sampleEntry();
    final output = MarkdownExportService.renderBook(
      MarkdownTemplate.parse(template),
      entry,
    );
    if (!context.mounted) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(AppStrings.markdownTemplatePreview),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    AppStrings.markdownTemplatePreviewSample,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              SelectableText(output, style: _monospace.copyWith(fontSize: 12)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(AppStrings.close),
          ),
        ],
      ),
    );
  }

  /// プレビューに使う見本の本
  static MarkdownBookEntry _sampleEntry() {
    final now = DateTime.now();
    return MarkdownBookEntry(
      book: Book(
        id: 'sample',
        title: 'こころ',
        author: '夏目漱石',
        publisher: '岩波書店',
        status: ReadingStatus.reading,
        createdAt: now,
        startedAt: now,
        rating: 4,
        price: 1980,
        totalPages: 320,
        currentPage: 120,
      ),
      tags: [Tag(id: 0, name: '小説', createdAt: now)],
      memos: [
        BookMemo(
          id: 0,
          bookId: 'sample',
          type: MemoType.quote,
          content: '精神的に向上心のないものは馬鹿だ',
          page: 123,
          section: '下 先生と遺書',
          comment: 'K に言った言葉が、そのまま先生に返ってくる場面',
          createdAt: now,
          updatedAt: now,
        ),
        BookMemo(
          id: 1,
          bookId: 'sample',
          type: MemoType.note,
          content: '先生の手紙は、読み返すたびに印象が変わる',
          page: 200,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );
  }

  static Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String action,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}

/// 使える項目の一覧（押すと入力欄に入る）
class _FieldList extends StatelessWidget {
  const _FieldList({required this.onInsert});

  final ValueChanged<String> onInsert;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scalars = MarkdownTemplateFields.all.where((f) => !f.isList);
    final lists = MarkdownTemplateFields.all.where((f) => f.isList);

    Widget fieldTile(String insert, String key, {double indent = 0}) {
      return ListTile(
        dense: true,
        contentPadding: EdgeInsets.only(left: 16 + indent, right: 16),
        title: Text(insert, style: _monospace.copyWith(fontSize: 13)),
        subtitle: Text(AppStrings.templateFieldDescriptions[key] ?? ''),
        trailing: Icon(Icons.add, color: theme.colorScheme.primary),
        onTap: () => onInsert(insert),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExpansionTile(
          title: const Text(AppStrings.markdownTemplateFieldsTitle),
          children: [
            for (final field in scalars)
              fieldTile('{{${field.name}}}', field.name),
          ],
        ),
        ExpansionTile(
          title: const Text(AppStrings.markdownTemplateListFieldsTitle),
          children: [
            for (final field in lists) ...[
              fieldTile('{{#${field.name}}}\n\n{{/${field.name}}}', field.name),
              for (final child in field.children)
                fieldTile(
                  '{{${child.name}}}',
                  '${field.name}.${child.name}',
                  indent: 24,
                ),
            ],
          ],
        ),
      ],
    );
  }
}
