import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/utils/markdown_template.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// Markdown の書き出しに使う、自分のテンプレートの設定
class MarkdownTemplateSettings {
  const MarkdownTemplateSettings({this.enabled = false, this.template = ''});

  /// 自分のテンプレートを使うか
  final bool enabled;

  /// テンプレートの本文
  final String template;

  /// 書き出しに使うテンプレート（使わない・空・書き方の誤りがあれば null）
  MarkdownTemplate? get activeTemplate {
    if (!enabled || template.trim().isEmpty) {
      return null;
    }
    try {
      return MarkdownTemplate.parse(template);
    } on MarkdownTemplateException {
      return null;
    }
  }
}

/// 自分のテンプレートの設定（端末に保存する）
class MarkdownTemplateNotifier extends Notifier<MarkdownTemplateSettings> {
  static const _enabledKey = 'markdown_template_enabled';
  static const _templateKey = 'markdown_template';

  @override
  MarkdownTemplateSettings build() {
    final preferences = ref.read(sharedPreferencesProvider);
    return MarkdownTemplateSettings(
      enabled: preferences.getBool(_enabledKey) ?? false,
      template: preferences.getString(_templateKey) ?? '',
    );
  }

  /// 設定を保存する
  Future<void> save({required bool enabled, required String template}) async {
    state = MarkdownTemplateSettings(enabled: enabled, template: template);
    final preferences = ref.read(sharedPreferencesProvider);
    await preferences.setBool(_enabledKey, enabled);
    await preferences.setString(_templateKey, template);
  }
}

final markdownTemplateProvider =
    NotifierProvider<MarkdownTemplateNotifier, MarkdownTemplateSettings>(
      MarkdownTemplateNotifier.new,
    );
