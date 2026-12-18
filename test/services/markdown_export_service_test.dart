import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/services/markdown_export_service.dart';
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
      expect(
        markdown,
        contains('#### フレーズ（p.123・下 先生と遺書・2026/12/03）\n\n向上心のないものは馬鹿だ'),
      );
      expect(markdown, contains('1行目\n2行目'));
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
}
