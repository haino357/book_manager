/// Markdown の書き出しに使う、簡単なテンプレート
///
/// Mustache の一部の書き方に対応する。
/// - `{{name}}`: 値を入れる（値が無ければ何も入れない）
/// - `{{#name}}…{{/name}}`: 値が一覧ならくり返し、値があれば1回だけ書く
/// - `{{^name}}…{{/name}}`: 値が無いときだけ書く
/// - `{{! コメント }}`: 何も書かない
///
/// `{{#…}}` などのタグだけの行は、行ごと取り除く（余計な空行を作らないため）。
/// HTML のエスケープはしない（Markdown として、そのまま書き出すため）。
class MarkdownTemplate {
  MarkdownTemplate._(this._nodes, this.variableNames);

  /// テンプレートを読み込む。書き方が正しくなければ [MarkdownTemplateException] を投げる
  factory MarkdownTemplate.parse(String source) {
    final names = <String>{};
    final nodes = _Parser(source, names).parse();
    return MarkdownTemplate._(nodes, names);
  }

  final List<_Node> _nodes;

  /// テンプレートで使っている項目名（くり返しの中の項目も含む）
  final Set<String> variableNames;

  /// 値を入れて文字列にする
  ///
  /// [context] の値は String・num・bool・null・`List<Map<String, Object?>>`。
  /// くり返しの中では、くり返している要素の項目を先に探し、無ければ外側の項目を使う。
  String render(Map<String, Object?> context) {
    final buffer = StringBuffer();
    _renderNodes(_nodes, [context], buffer);
    return buffer.toString();
  }

  static void _renderNodes(
    List<_Node> nodes,
    List<Map<String, Object?>> stack,
    StringBuffer buffer,
  ) {
    for (final node in nodes) {
      switch (node) {
        case _Text(:final text):
          buffer.write(text);
        case _Variable(:final name):
          final value = _lookup(stack, name);
          if (value != null && value is! List && value != false) {
            buffer.write(value);
          }
        case _Section(:final name, :final children, :final inverted):
          final value = _lookup(stack, name);
          if (inverted) {
            if (!_isTruthy(value)) {
              _renderNodes(children, stack, buffer);
            }
          } else if (value is List) {
            for (final item in value) {
              final itemContext = item is Map<String, Object?>
                  ? item
                  : <String, Object?>{'.': item};
              _renderNodes(children, [...stack, itemContext], buffer);
            }
          } else if (_isTruthy(value)) {
            _renderNodes(children, stack, buffer);
          }
      }
    }
  }

  static Object? _lookup(List<Map<String, Object?>> stack, String name) {
    for (final context in stack.reversed) {
      if (context.containsKey(name)) {
        return context[name];
      }
    }
    return null;
  }

  static bool _isTruthy(Object? value) {
    return switch (value) {
      null => false,
      false => false,
      String() => value.isNotEmpty,
      List() => value.isNotEmpty,
      _ => true,
    };
  }
}

/// テンプレートの書き方の誤り
class MarkdownTemplateException implements Exception {
  const MarkdownTemplateException(this.kind, {required this.line, this.name});

  final MarkdownTemplateErrorKind kind;

  /// 誤りがある行（1から数える）
  final int line;

  /// 関係する項目名
  final String? name;

  @override
  String toString() => 'MarkdownTemplateException($kind, line $line, $name)';
}

/// テンプレートの誤りの種類
enum MarkdownTemplateErrorKind {
  /// `{{` に対応する `}}` が無い
  unclosedTag,

  /// 項目名が空
  emptyName,

  /// `{{#name}}` に対応する `{{/name}}` が無い
  unclosedSection,

  /// `{{/name}}` に対応する `{{#name}}` が無い、または名前が違う
  unexpectedClose,
}

sealed class _Node {
  const _Node();
}

class _Text extends _Node {
  const _Text(this.text);
  final String text;
}

class _Variable extends _Node {
  const _Variable(this.name);
  final String name;
}

class _Section extends _Node {
  _Section(this.name, {required this.inverted, required this.line});
  final String name;
  final bool inverted;
  final int line;
  final List<_Node> children = [];
}

class _Parser {
  _Parser(this.source, this.names);

  final String source;
  final Set<String> names;

  List<_Node> parse() {
    final root = <_Node>[];
    final open = <_Section>[];
    List<_Node> current() => open.isEmpty ? root : open.last.children;

    var index = 0;
    while (index < source.length) {
      final start = source.indexOf('{{', index);
      if (start < 0) {
        current().add(_Text(source.substring(index)));
        break;
      }
      final end = source.indexOf('}}', start + 2);
      if (end < 0) {
        throw MarkdownTemplateException(
          MarkdownTemplateErrorKind.unclosedTag,
          line: _lineOf(start),
        );
      }
      final content = source.substring(start + 2, end).trim();
      final sigil = content.isEmpty ? '' : content[0];
      final isBlockTag = sigil == '#' || sigil == '^' || sigil == '/';
      final isComment = sigil == '!';

      // タグだけの行は、行ごと取り除く
      var textEnd = start;
      var next = end + 2;
      if (isBlockTag || isComment) {
        final lineStart = start == 0
            ? 0
            : source.lastIndexOf('\n', start - 1) + 1;
        final newline = source.indexOf('\n', next);
        final lineEnd = newline < 0 ? source.length : newline;
        final before = source.substring(lineStart, start);
        final after = source.substring(next, lineEnd);
        if (before.trim().isEmpty && after.trim().isEmpty) {
          textEnd = lineStart;
          next = newline < 0 ? source.length : newline + 1;
        }
      }
      if (textEnd > index) {
        current().add(_Text(source.substring(index, textEnd)));
      }

      final line = _lineOf(start);
      if (isComment) {
        // 何もしない
      } else if (isBlockTag) {
        final name = content.substring(1).trim();
        if (name.isEmpty) {
          throw MarkdownTemplateException(
            MarkdownTemplateErrorKind.emptyName,
            line: line,
          );
        }
        if (sigil == '/') {
          if (open.isEmpty || open.last.name != name) {
            throw MarkdownTemplateException(
              MarkdownTemplateErrorKind.unexpectedClose,
              line: line,
              name: name,
            );
          }
          open.removeLast();
        } else {
          names.add(name);
          final section = _Section(name, inverted: sigil == '^', line: line);
          current().add(section);
          open.add(section);
        }
      } else {
        if (content.isEmpty) {
          throw MarkdownTemplateException(
            MarkdownTemplateErrorKind.emptyName,
            line: line,
          );
        }
        names.add(content);
        current().add(_Variable(content));
      }
      index = next;
    }

    if (open.isNotEmpty) {
      throw MarkdownTemplateException(
        MarkdownTemplateErrorKind.unclosedSection,
        line: open.last.line,
        name: open.last.name,
      );
    }
    return root;
  }

  int _lineOf(int offset) =>
      '\n'.allMatches(source.substring(0, offset)).length + 1;
}
