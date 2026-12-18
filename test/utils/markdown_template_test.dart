import 'package:book_manager/utils/markdown_template.dart';
import 'package:flutter_test/flutter_test.dart';

String _render(String source, Map<String, Object?> context) =>
    MarkdownTemplate.parse(source).render(context);

MarkdownTemplateException _error(String source) {
  try {
    MarkdownTemplate.parse(source);
  } on MarkdownTemplateException catch (e) {
    return e;
  }
  fail('誤りになるはず: $source');
}

void main() {
  group('値を入れる', () {
    test('{{name}} に値を入れ、無い値・null は空にする', () {
      expect(
        _render('# {{title}}（{{author}}）{{missing}}', {
          'title': 'こころ',
          'author': null,
        }),
        '# こころ（）',
      );
    });

    test('数はそのまま、前後の空白は無視し、HTML のエスケープはしない', () {
      expect(
        _render('{{ rating }} / {{html}}', {'rating': 4, 'html': '<b>&</b>'}),
        '4 / <b>&</b>',
      );
    });

    test('false と一覧は値として書かない', () {
      expect(
        _render('[{{favorite}}][{{tags}}]', {
          'favorite': false,
          'tags': [
            {'name': 'a'},
          ],
        }),
        '[][]',
      );
    });
  });

  group('{{#…}} と {{^…}}', () {
    test('一覧ならくり返し、中では要素の項目を使う', () {
      expect(
        _render('{{#tags}}#{{name}} {{/tags}}', {
          'tags': [
            {'name': '小説'},
            {'name': '純文学'},
          ],
        }),
        '#小説 #純文学 ',
      );
    });

    test('くり返しの中で、要素に無い項目は外側の値を使う', () {
      expect(
        _render('{{#memos}}{{title}}: {{content}}\n{{/memos}}', {
          'title': 'こころ',
          'memos': [
            {'content': 'A'},
            {'content': 'B'},
          ],
        }),
        'こころ: A\nこころ: B\n',
      );
    });

    test('値があるときだけ書く（null・空文字・false・空の一覧は書かない）', () {
      const source = '{{#v}}あり{{/v}}{{^v}}なし{{/v}}';
      expect(_render(source, {'v': 'x'}), 'あり');
      expect(_render(source, {'v': 0}), 'あり');
      expect(_render(source, {'v': true}), 'あり');
      expect(_render(source, {'v': null}), 'なし');
      expect(_render(source, {'v': ''}), 'なし');
      expect(_render(source, {'v': false}), 'なし');
      expect(_render(source, {'v': <Object?>[]}), 'なし');
      expect(_render(source, {}), 'なし');
    });

    test('入れ子にできる', () {
      expect(
        _render(
          '{{#memos}}{{#page}}p.{{page}} {{/page}}{{content}};{{/memos}}',
          {
            'memos': [
              {'content': 'A', 'page': 12},
              {'content': 'B', 'page': null},
            ],
          },
        ),
        'p.12 A;B;',
      );
    });
  });

  group('空行の扱い', () {
    test('{{#…}} などのタグだけの行は、行ごと取り除く', () {
      const source = '---\n{{#author}}\nauthor: {{author}}\n{{/author}}\nend\n';
      expect(_render(source, {'author': '漱石'}), '---\nauthor: 漱石\nend\n');
      expect(_render(source, {}), '---\nend\n');
    });

    test('一覧のくり返しでも余計な空行を作らない', () {
      const source = 'tags:\n{{#tags}}\n  - {{name}}\n{{/tags}}\n';
      expect(
        _render(source, {
          'tags': [
            {'name': 'a'},
            {'name': 'b'},
          ],
        }),
        'tags:\n  - a\n  - b\n',
      );
    });

    test('文の途中のタグは行を消さない', () {
      expect(_render('A {{#v}}B{{/v}} C\n', {'v': true}), 'A B C\n');
    });

    test('{{! コメント }} は何も書かない', () {
      expect(_render('{{! メモ }}\nA{{!x}}B\n', {}), 'AB\n');
    });
  });

  group('書き方の誤り', () {
    test('「}}」で閉じていない', () {
      final e = _error('A\n{{title');
      expect(e.kind, MarkdownTemplateErrorKind.unclosedTag);
      expect(e.line, 2);
    });

    test('項目名が空', () {
      expect(_error('{{}}').kind, MarkdownTemplateErrorKind.emptyName);
      expect(_error('{{#}}{{/}}').kind, MarkdownTemplateErrorKind.emptyName);
    });

    test('{{#…}} を閉じていない', () {
      final e = _error('A\nB\n{{#memos}}\n{{content}}');
      expect(e.kind, MarkdownTemplateErrorKind.unclosedSection);
      expect(e.line, 3);
      expect(e.name, 'memos');
    });

    test('{{/…}} の名前が違う・対応する {{#…}} が無い', () {
      final e = _error('{{#memos}}\n{{/tags}}');
      expect(e.kind, MarkdownTemplateErrorKind.unexpectedClose);
      expect(e.line, 2);
      expect(e.name, 'tags');
      expect(
        _error('{{/memos}}').kind,
        MarkdownTemplateErrorKind.unexpectedClose,
      );
    });
  });

  test('使っている項目名を返す', () {
    final template = MarkdownTemplate.parse(
      '{{title}}{{#memos}}{{content}}{{/memos}}{{^rating}}-{{/rating}}{{! c }}',
    );
    expect(template.variableNames, {'title', 'memos', 'content', 'rating'});
  });
}
