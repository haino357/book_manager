import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/book_memo.dart';
import 'package:book_manager/models/memo_image.dart';
import 'package:book_manager/services/markdown_export_service.dart';
import 'package:book_manager/utils/markdown_template.dart';
import 'package:flutter_test/flutter_test.dart';

int _ms(int year, int month, int day) =>
    DateTime(year, month, day).millisecondsSinceEpoch;

/// バックアップと同じ形の表のデータ（2冊。こころにはメモ・購入情報・履歴などが付く）
Map<String, List<Map<String, Object?>>> _tables() {
  return {
    'books': [
      {
        'id': 'a',
        'title': 'こころ',
        'author': '夏目漱石',
        'publisher': '岩波書店',
        'isbn': '9784003101018',
        'status': ReadingStatus.reading.value,
        'created_at': _ms(2026, 1, 15),
        'started_at': _ms(2026, 12, 1),
        'rating': 4,
        'price': 1980,
        'is_favorite': 1,
        'total_pages': 320,
        'current_page': 120,
      },
      {
        'id': 'b',
        'title': '三四郎',
        'author': '',
        'status': ReadingStatus.tsundoku.value,
        'created_at': _ms(2026, 2, 1),
        'is_favorite': 0,
        'next_order': 2,
      },
    ],
    'book_memos': [
      {
        'id': 1,
        'book_id': 'a',
        'type': 1,
        'content': '向上心のないものは馬鹿だ',
        'page': 123,
        'section': '下 先生と遺書',
        'created_at': _ms(2026, 12, 3),
        'updated_at': _ms(2026, 12, 3),
      },
      {
        'id': 2,
        'book_id': 'a',
        'type': 3,
        'content': '1行目\n2行目',
        'created_at': _ms(2026, 12, 2),
        'updated_at': _ms(2026, 12, 2),
      },
    ],
    'purchase_info': [
      {
        'id': 1,
        'book_id': 'a',
        'format': 1,
        'platform': 10,
        'subscription': 1,
        'purchased_at': _ms(2026, 11, 30),
        'price': 0,
        'note': 'セールで | 購入',
      },
    ],
    'reading_histories': [
      {
        'id': 1,
        'book_id': 'a',
        'started_at': _ms(2025, 6, 1),
        'completed_at': _ms(2025, 7, 15),
      },
    ],
    'reading_logs': [
      // 同じ日の記録は1日と数える。本の無い記録は数えない
      {'id': 1, 'date': _ms(2026, 12, 1), 'book_id': 'a', 'created_at': 0},
      {'id': 2, 'date': _ms(2026, 12, 1), 'book_id': 'a', 'created_at': 0},
      {'id': 3, 'date': _ms(2026, 12, 2), 'book_id': 'a', 'created_at': 0},
      {'id': 4, 'date': _ms(2026, 12, 3), 'book_id': null, 'created_at': 0},
    ],
    'tags': [
      {'id': 1, 'name': '純文学', 'created_at': 0},
      {'id': 2, 'name': 'Japanese Novel', 'created_at': 0},
    ],
    'book_tags': [
      {'book_id': 'a', 'tag_id': 1},
      {'book_id': 'a', 'tag_id': 2},
    ],
  };
}

void main() {
  final entries = MarkdownExportService.entriesFromTables(_tables());
  final now = DateTime(2026, 12, 18, 9, 5);

  group('entriesFromTables', () {
    test('本ごとにタグ・メモ・購入情報・履歴・読書日数をまとめる', () {
      // 新しく登録した本から並べる
      expect(entries.map((e) => e.book.title), ['三四郎', 'こころ']);

      final kokoro = entries.last;
      expect(kokoro.tags.map((t) => t.name), ['Japanese Novel', '純文学']);
      // メモは書いた順
      expect(kokoro.memos.map((m) => m.id), [2, 1]);
      expect(kokoro.purchases, hasLength(1));
      expect(kokoro.histories, hasLength(1));
      expect(kokoro.readingDays, 2);

      final sanshiro = entries.first;
      expect(sanshiro.tags, isEmpty);
      expect(sanshiro.memos, isEmpty);
      expect(sanshiro.readingDays, 0);
    });

    test('データが無ければ空', () {
      expect(MarkdownExportService.entriesFromTables({}), isEmpty);
    });
  });

  group('1つのファイル（AI 向け）', () {
    final markdown = MarkdownExportService.buildSingleFile(entries, now: now);

    test('先頭に書き出した日時・冊数・ステータスの意味を書く', () {
      expect(markdown, startsWith('# 本棚の記録（Tsundoku から書き出し）\n'));
      expect(markdown, contains('- 書き出した日時: 2026/12/18 09:05'));
      expect(markdown, contains('- 冊数: 2冊（積読 1・読書中 1）'));
      expect(markdown, contains('積読 = 買ったがまだ読んでいない本'));
    });

    test('本ごとに見出しと箇条書きで書き、未設定の項目は省く', () {
      expect(markdown, contains('## こころ\n'));
      expect(markdown, contains('- 著者: 夏目漱石'));
      expect(markdown, contains('- 評価: 4 / 5'));
      expect(markdown, contains('- タグ: Japanese Novel、純文学'));
      expect(markdown, contains('- お気に入り'));
      expect(markdown, contains('- 次に読む: 2番目'));
      expect(markdown, contains('- 読んだページ: 120 / 320ページ（37%）'));
      expect(markdown, contains('- 読んだ期間: 2026/12/01 〜\n'));
      expect(markdown, contains('- 前回の読書: 2025/06/01 〜 2025/07/15'));
      expect(markdown, contains('- 読書カレンダーに記録した日数: 2日'));
      expect(markdown, contains('- 定価: ¥1,980'));
      expect(
        markdown,
        contains('  - 電子書籍・Kindle・読み放題（Kindle+）・2026/11/30・¥0・セールで | 購入'),
      );

      // 三四郎は著者が空・評価なし・メモなし
      final sanshiro = markdown.substring(
        markdown.indexOf('## 三四郎'),
        markdown.indexOf('## こころ'),
      );
      expect(sanshiro, isNot(contains('著者')));
      expect(sanshiro, isNot(contains('評価')));
      expect(sanshiro, isNot(contains('### メモ')));
    });

    test('メモは種類・ページ・章・日付を見出しにし、本文の改行はそのまま残す', () {
      expect(markdown, contains('### メモ'));
      expect(markdown, contains('#### 感想（2026/12/02）\n\n1行目\n2行目'));
    });

    test('引用は > の引用にし、ページ・章は見出しではなく引用の最後に書く', () {
      // comment の列が無い（古いバックアップの）引用も、引用文だけで書ける
      expect(
        markdown,
        contains(
          '#### 引用（2026/12/03）\n\n'
          '> 向上心のないものは馬鹿だ\n>\n> ― p.123（下 先生と遺書）\n',
        ),
      );
    });

    test('AI 向けの説明に、引用とコメントの見分け方を書く', () {
      expect(markdown, contains('種類（引用・要約・感想など）'));
      expect(markdown, contains('> の中が本の文、その後に続く文が自分のコメント'));
    });

    test('本が無くても見出しは書ける', () {
      final empty = MarkdownExportService.buildSingleFile([], now: now);
      expect(empty, contains('- 冊数: 0冊'));
    });
  });

  group('1冊ずつのファイル（Obsidian 向け）', () {
    final kokoro = MarkdownExportService.buildBookNote(entries.last);

    test('YAML フロントマターに Properties を書く', () {
      expect(kokoro, startsWith('---\ntitle: "こころ"\n'));
      expect(kokoro, contains('author: "夏目漱石"\n'));
      expect(kokoro, contains('status: "読書中"\n'));
      expect(kokoro, contains('created_at: 2026-01-15\n'));
      expect(kokoro, contains('started_at: 2026-12-01\n'));
      expect(kokoro, isNot(contains('completed_at:')));
      expect(kokoro, contains('rating: 4\n'));
      expect(kokoro, contains('total_pages: 320\n'));
      expect(kokoro, contains('current_page: 120\n'));
      expect(kokoro, contains('favorite: true\n'));
      expect(kokoro, contains('formats:\n  - "電子書籍"\n'));
      expect(kokoro, contains('platforms:\n  - "Kindle"\n'));
      // タグの空白は「_」にする
      expect(
        kokoro,
        contains(
          'tags:\n  - "book"\n  - "読書中"\n  - "Japanese_Novel"\n  - "純文学"\n',
        ),
      );
    });

    test('本文に書籍情報・購入情報・読書履歴・メモを書く', () {
      expect(kokoro, contains('# こころ\n'));
      expect(kokoro, contains('| 評価 | ★★★★☆ |'));
      expect(kokoro, contains('## 購入情報'));
      // 表の中の「|」はエスケープする
      expect(kokoro, contains(r'セールで \| 購入'));
      expect(kokoro, contains('## 読書履歴'));
      expect(kokoro, contains('| 1 | 2025/06/01 | 2025/07/15 |'));
      expect(kokoro, contains('| 2 | 2026/12/01 | - |'));
      expect(kokoro, contains('## アプリのメモ'));
    });

    test('未設定の項目と、無い表は書かない', () {
      final sanshiro = MarkdownExportService.buildBookNote(entries.first);
      expect(sanshiro, isNot(contains('author:')));
      expect(sanshiro, isNot(contains('favorite:')));
      // 次に読むに入っている本だけ、順番を書く
      expect(sanshiro, contains('next_order: 2\n'));
      expect(sanshiro, contains('| 次に読む | 2番目 |'));
      expect(kokoro, isNot(contains('next_order:')));
      expect(kokoro, isNot(contains('次に読む')));
      expect(sanshiro, isNot(contains('## 購入情報')));
      expect(sanshiro, isNot(contains('## 読書履歴')));
      expect(sanshiro, isNot(contains('## アプリのメモ')));
    });

    test('タイトルの「"」と改行は YAML が壊れないようにする', () {
      final entry = MarkdownBookEntry(
        book: Book(
          id: 'x',
          title: '"引用"の\n本',
          author: '',
          status: ReadingStatus.completed,
          createdAt: DateTime(2026),
        ),
      );
      final note = MarkdownExportService.buildBookNote(entry);
      expect(note, contains(r'title: "\"引用\"の 本"'));
      // 読了の本には読んだページを書かない
      expect(note, isNot(contains('current_page')));
    });
  });

  group('ファイル名', () {
    test('使えない文字を「_」にし、空なら untitled にする', () {
      expect(
        MarkdownExportService.safeFileName('a/b\\c:d*e?f"g<h>i|j'),
        'a_b_c_d_e_f_g_h_i_j',
      );
      expect(MarkdownExportService.safeFileName('  '), 'untitled');
      expect(MarkdownExportService.safeFileName('.hidden'), 'hidden');
      expect(MarkdownExportService.safeFileName('あ' * 100).runes.length, 80);
    });

    test('同じタイトルの本には番号を付ける', () {
      Book book(String id) => Book(
        id: id,
        title: '同じタイトル',
        author: '',
        status: ReadingStatus.tsundoku,
        createdAt: DateTime(2026),
      );
      final files = MarkdownExportService.buildPerBookFiles([
        MarkdownBookEntry(book: book('1')),
        MarkdownBookEntry(book: book('2')),
        MarkdownBookEntry(book: book('3')),
      ]);
      expect(files.keys, ['同じタイトル.md', '同じタイトル_2.md', '同じタイトル_3.md']);
    });
  });

  test('ZIP の books フォルダに1冊1ファイルで入れる', () {
    final zip = ZipDecoder().decodeBytes(
      MarkdownExportService.buildZip(entries),
    );
    expect(zip.files.map((f) => f.name), ['books/三四郎.md', 'books/こころ.md']);
    final content = utf8.decode(zip.files.last.content);
    expect(content, contains('title: "こころ"'));
  });

  test('buildFile は書き出し方に合わせたファイル名と種類にする', () {
    final service = MarkdownExportService();
    final single = service.buildFile(
      entries,
      MarkdownExportFormat.singleFile,
      now: now,
    );
    expect(single.fileName, 'tsundoku-books-20261218-0905.md');
    expect(single.mimeType, 'text/markdown');
    expect(utf8.decode(single.bytes), contains('## こころ'));

    final zip = service.buildFile(
      entries,
      MarkdownExportFormat.perBookZip,
      now: now,
    );
    expect(zip.fileName, 'tsundoku-books-20261218-0905.zip');
    expect(zip.mimeType, 'application/zip');
  });

  group('自分のテンプレート', () {
    test('標準のテンプレートは書き方が正しく、使える項目だけを使う', () {
      final template = MarkdownTemplate.parse(
        MarkdownExportService.defaultTemplate,
      );
      expect(
        template.variableNames.difference(MarkdownTemplateFields.names),
        isEmpty,
      );
    });

    test('テンプレートに渡す値と、使える項目の一覧・説明が揃っている', () {
      final context = MarkdownExportService.templateContext(entries.last);
      expect(
        context.keys.toSet(),
        MarkdownTemplateFields.all.map((f) => f.name).toSet(),
      );
      for (final field in MarkdownTemplateFields.all) {
        expect(
          AppStrings.templateFieldDescriptions,
          contains(field.name),
          reason: field.name,
        );
        for (final child in field.children) {
          expect(
            AppStrings.templateFieldDescriptions,
            contains('${field.name}.${child.name}'),
          );
          // 一覧の要素には、項目の一覧のとおりの値がある
          final items = context[field.name]! as List<Map<String, Object?>>;
          for (final item in items) {
            expect(item, contains(child.name));
          }
        }
      }
    });

    test('1冊分の値を入れる（未設定は null、日付は YYYY-MM-DD）', () {
      final kokoro = MarkdownExportService.templateContext(entries.last);
      expect(kokoro['title'], 'こころ');
      expect(kokoro['stars'], '★★★★☆');
      expect(kokoro['price'], '¥1,980');
      expect(kokoro['progress'], 37);
      expect(kokoro['started_at'], '2026-12-01');
      expect(kokoro['completed_at'], isNull);
      expect(kokoro['reading_days'], 2);
      expect((kokoro['tags']! as List).first, {
        'name': 'Japanese Novel',
        'tag': 'Japanese_Novel',
      });

      final sanshiro = MarkdownExportService.templateContext(entries.first);
      expect(sanshiro['author'], isNull);
      expect(sanshiro['publisher'], isNull);
      expect(sanshiro['reading_days'], isNull);
      expect(sanshiro['progress'], isNull);
      expect(sanshiro['next_order'], 2);
      expect(
        MarkdownExportService.templateContext(entries.last)['next_order'],
        isNull,
      );
    });

    test('テンプレートの {{publisher}} に出版社を入れる（未入力なら書かない）', () {
      final template = MarkdownTemplate.parse(
        '{{title}}{{#publisher}}（{{publisher}}）{{/publisher}}',
      );
      expect(
        MarkdownExportService.renderBook(template, entries.last),
        'こころ（岩波書店）',
      );
      expect(MarkdownExportService.renderBook(template, entries.first), '三四郎');
    });

    test('標準のテンプレートで1冊分を書く', () {
      final note = MarkdownExportService.renderBook(
        MarkdownTemplate.parse(MarkdownExportService.defaultTemplate),
        entries.last,
      );
      expect(note, startsWith('---\ntitle: "こころ"\nauthor: "夏目漱石"\n'));
      expect(
        note,
        contains('tags:\n  - book\n  - Japanese_Novel\n  - 純文学\n---'),
      );
      expect(note, contains('- 進み具合: 120 / 320ページ（37%）'));
      expect(note, contains('- 購入: 電子書籍・Kindle・2026-11-30・¥0'));
      expect(
        note,
        contains('## 引用\n\n> 向上心のないものは馬鹿だ\n>\n> ― p.123（下 先生と遺書）\n'),
      );
      expect(note, contains('## 感想\n\n1行目\n2行目'));
      // 未設定の項目の行は出さない
      expect(note, isNot(contains('completed_at')));
    });

    test('1冊ずつのファイルと1つのファイルの両方で、テンプレートを使う', () {
      final template = MarkdownTemplate.parse('# {{title}}');

      final files = MarkdownExportService.buildPerBookFiles(
        entries,
        template: template,
      );
      expect(files['こころ.md'], '# こころ\n');

      final single = MarkdownExportService.buildSingleFile(
        entries,
        now: now,
        template: template,
      );
      // 先頭の説明は残し、本ごとの部分だけをテンプレートで書く
      expect(single, startsWith('# 本棚の記録（Tsundoku から書き出し）'));
      expect(single, endsWith('\n# 三四郎\n\n# こころ\n'));
      expect(single, isNot(contains('- 著者: 夏目漱石')));
    });
  });

  group('引用', () {
    final created = DateTime(2026, 12, 3);
    BookMemo quote({
      String content = '向上心のないものは馬鹿だ',
      int? page,
      String? section,
      String? comment,
      MemoType type = MemoType.quote,
    }) => BookMemo(
      id: 1,
      bookId: 'a',
      type: type,
      content: content,
      page: page,
      section: section,
      comment: comment,
      createdAt: created,
      updatedAt: created,
    );
    MarkdownBookEntry entryOf(BookMemo memo) => MarkdownBookEntry(
      book: Book(
        id: 'a',
        title: 'こころ',
        author: '夏目漱石',
        status: ReadingStatus.reading,
        createdAt: created,
      ),
      memos: [memo],
    );

    test('コメントは引用のあとに空行をはさんで書く（複数行の引用は各行に >）', () {
      final entry = entryOf(
        quote(
          content: '精神的に\n\n向上心のないものは馬鹿だ',
          page: 123,
          comment: '先生に返ってくる言葉\n2行目',
        ),
      );
      const expected =
          '> 精神的に\n>\n> 向上心のないものは馬鹿だ\n>\n> ― p.123\n\n先生に返ってくる言葉\n2行目\n';

      expect(
        MarkdownExportService.buildSingleFile([entry], now: created),
        contains('#### 引用（2026/12/03）\n\n$expected'),
      );
      expect(
        MarkdownExportService.buildBookNote(entry),
        contains('### 引用（2026/12/03）\n\n$expected'),
      );
    });

    test('ページも章も無ければ、出どころの行は書かない', () {
      final note = MarkdownExportService.buildBookNote(entryOf(quote()));
      expect(note, contains('### 引用（2026/12/03）\n\n> 向上心のないものは馬鹿だ\n'));
      expect(note, isNot(contains('―')));
    });

    test('章だけなら「― 章」', () {
      final note = MarkdownExportService.buildBookNote(
        entryOf(quote(section: ' 第3章 ')),
      );
      expect(note, contains('> 向上心のないものは馬鹿だ\n>\n> ― 第3章\n'));
    });

    test('テンプレートに引用の値を渡す（引用でなければコメントも渡さない）', () {
      final context = MarkdownExportService.templateContext(
        entryOf(quote(page: 5, section: '序章', comment: ' 考え ')),
      );
      final memo = (context['memos']! as List).single as Map<String, Object?>;
      expect(memo['quote'], isTrue);
      expect(memo['comment'], '考え');
      expect(memo['quote_block'], '> 向上心のないものは馬鹿だ\n>\n> ― p.5（序章）');

      final note = MarkdownExportService.templateContext(
        entryOf(quote(type: MemoType.note, comment: '残っていた値')),
      );
      final noteMemo = (note['memos']! as List).single as Map<String, Object?>;
      expect(noteMemo['quote'], isFalse);
      expect(noteMemo['comment'], isNull);
      expect(noteMemo['quote_block'], isNull);
    });

    test('標準のテンプレート: 引用は > の引用とコメント、ほかのメモは本文', () {
      final template = MarkdownTemplate.parse(
        MarkdownExportService.defaultTemplate,
      );
      final quoted = MarkdownExportService.renderBook(
        template,
        entryOf(quote(page: 5, comment: '考え')),
      );
      expect(quoted, contains('## 引用\n\n> 向上心のないものは馬鹿だ\n>\n> ― p.5\n\n考え\n'));

      final note = MarkdownExportService.renderBook(
        template,
        entryOf(quote(type: MemoType.note, content: 'ふつうのメモ', page: 9)),
      );
      expect(note, contains('## 読書メモ（p.9）\n\nふつうのメモ\n'));
      expect(note, isNot(contains('>')));
    });
  });

  group('メモの写真', () {
    final created = DateTime(2026, 12, 3);
    MemoImage image(int order, String name) => MemoImage(
      id: order + 1,
      memoId: 1,
      fileName: name,
      sortOrder: order,
      createdAt: created,
    );
    MarkdownBookEntry entryOf({String content = '図のメモ'}) => MarkdownBookEntry(
      book: Book(
        id: 'a',
        title: 'こころ',
        author: '夏目漱石',
        status: ReadingStatus.reading,
        createdAt: created,
      ),
      memos: [
        BookMemo(
          id: 1,
          bookId: 'a',
          type: MemoType.note,
          content: content,
          images: [image(0, 'p1.jpg'), image(1, 'p2.jpg')],
          createdAt: created,
          updatedAt: created,
        ),
      ],
    );

    test('表のデータから、メモに写真を並び順どおりに付ける', () {
      final entries = MarkdownExportService.entriesFromTables({
        'books': [
          {'id': 'a', 'title': 'こころ', 'status': 2, 'created_at': 0},
        ],
        'book_memos': [
          {
            'id': 1,
            'book_id': 'a',
            'type': 0,
            'content': 'x',
            'created_at': 0,
            'updated_at': 0,
          },
        ],
        'memo_images': [
          {
            'id': 1,
            'memo_id': 1,
            'path': 'second.jpg',
            'sort_order': 1,
            'created_at': 0,
          },
          {
            'id': 2,
            'memo_id': 1,
            'path': 'first.jpg',
            'sort_order': 0,
            'created_at': 0,
          },
        ],
      });

      final memo = entries.single.memos.single;
      expect(memo.images.map((i) => i.fileName), ['first.jpg', 'second.jpg']);
      expect(MarkdownExportService.imageFileNames(entries), {
        'first.jpg',
        'second.jpg',
      });
    });

    test('1冊1ファイルでは ![](images/…) で写真を表示する', () {
      final note = MarkdownExportService.buildBookNote(entryOf());
      expect(
        note,
        contains(
          '### 読書メモ（2026/12/03）\n\n図のメモ\n\n'
          '![](images/p1.jpg)\n![](images/p2.jpg)\n',
        ),
      );
    });

    test('写真だけのメモは、本文の代わりに写真だけを書く', () {
      final note = MarkdownExportService.buildBookNote(entryOf(content: ''));
      expect(
        note,
        contains(
          '### 読書メモ（2026/12/03）\n\n![](images/p1.jpg)\n![](images/p2.jpg)\n',
        ),
      );
    });

    test('1つのファイルには写真を入れず、枚数だけを書く', () {
      final markdown = MarkdownExportService.buildSingleFile([
        entryOf(),
      ], now: created);
      expect(markdown, contains('#### 読書メモ（2026/12/03）\n\n図のメモ\n\n（写真 2枚）\n'));
      expect(markdown, isNot(contains('![](')));
      expect(markdown, contains('「（写真 N枚）」はメモに写真を付けていることを示します'));
    });

    test('ZIP では写真を books/images/ に入れる', () {
      final bytes = MarkdownExportService.buildZip(
        [entryOf()],
        images: {
          'p1.jpg': Uint8List.fromList([1]),
          'p2.jpg': Uint8List.fromList([2]),
        },
      );
      final archive = ZipDecoder().decodeBytes(bytes);
      expect(
        archive.files.map((f) => f.name),
        containsAll([
          'books/こころ.md',
          'books/images/p1.jpg',
          'books/images/p2.jpg',
        ]),
      );
      expect(archive.findFile('books/images/p2.jpg')!.content, [2]);
    });

    test('テンプレート: 1冊1ファイルでは images、どちらでも image_count を渡す', () {
      Map<String, Object?> memoOf(Map<String, Object?> context) =>
          (context['memos']! as List).single as Map<String, Object?>;

      final perBook = memoOf(MarkdownExportService.templateContext(entryOf()));
      expect(perBook['images'], '![](images/p1.jpg)\n![](images/p2.jpg)');
      expect(perBook['image_count'], 2);

      final single = memoOf(
        MarkdownExportService.templateContext(entryOf(), embedImages: false),
      );
      expect(single['images'], isNull);
      expect(single['image_count'], 2);

      // 標準のテンプレートは、本文のあとに写真を続ける
      final note = MarkdownExportService.renderBook(
        MarkdownTemplate.parse(MarkdownExportService.defaultTemplate),
        entryOf(),
      );
      expect(
        note,
        contains('図のメモ\n\n![](images/p1.jpg)\n![](images/p2.jpg)\n'),
      );
      // 1つのファイルに自分のテンプレートで書くときは、写真を参照しない
      final singleFile = MarkdownExportService.buildSingleFile(
        [entryOf()],
        now: created,
        template: MarkdownTemplate.parse(MarkdownExportService.defaultTemplate),
      );
      expect(singleFile, isNot(contains('![](')));
    });
  });
}
