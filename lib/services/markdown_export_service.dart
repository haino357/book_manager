import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/book_memo.dart';
import 'package:book_manager/models/memo_image.dart';
import 'package:book_manager/models/purchase_info.dart';
import 'package:book_manager/models/reading_history.dart';
import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/models/tag.dart';
import 'package:book_manager/utils/currency_formatter.dart';
import 'package:book_manager/utils/date_formatter.dart';
import 'package:book_manager/utils/markdown_template.dart';

/// Markdown の書き出し方
enum MarkdownExportFormat {
  /// 全ての本を1つのファイルにまとめる（AI に渡す用）
  singleFile,

  /// 1冊を1つのファイルにし、ZIP にまとめる（Obsidian などのメモアプリ用）
  perBookZip,
}

/// 1冊分の書き出す内容（本と、それに付くデータ）
class MarkdownBookEntry {
  const MarkdownBookEntry({
    required this.book,
    this.tags = const [],
    this.memos = const [],
    this.purchases = const [],
    this.histories = const [],
    this.readingDays = 0,
  });

  final Book book;
  final List<Tag> tags;
  final List<BookMemo> memos;
  final List<PurchaseInfo> purchases;

  /// 過去の読書（「もう一度読む」の前の読書。今の読書は [book] の日付）
  final List<ReadingHistory> histories;

  /// 読書カレンダーに記録した日数
  final int readingDays;
}

/// 書き出したファイル
class MarkdownExportFile {
  const MarkdownExportFile({
    required this.fileName,
    required this.bytes,
    required this.mimeType,
  });

  final String fileName;
  final Uint8List bytes;
  final String mimeType;
}

/// 本のデータを Markdown にするサービス
///
/// ここで作る見出しや項目名は書き出すファイルの中身で、画面の文言ではないため
/// AppStrings ではなくこのファイルにまとめる（ステータス名などは画面と同じものを使う）。
class MarkdownExportService {
  MarkdownExportService({DatabaseHelper? databaseHelper})
    : _db = databaseHelper ?? DatabaseHelper();

  final DatabaseHelper _db;

  /// DB の全データから、1冊ごとの書き出す内容を作る
  Future<List<MarkdownBookEntry>> loadEntries() async {
    final tables = await _db.queryAllTablesForBackup();
    return entriesFromTables(tables);
  }

  /// 書き出し方に合わせてファイルを作る
  ///
  /// [template] を渡すと、1冊分をそのテンプレートで書く（自分のテンプレート）。
  MarkdownExportFile buildFile(
    List<MarkdownBookEntry> entries,
    MarkdownExportFormat format, {
    required DateTime now,
    MarkdownTemplate? template,
    Map<String, Uint8List> images = const {},
  }) {
    final stamp = _fileStamp(now);
    return switch (format) {
      MarkdownExportFormat.singleFile => MarkdownExportFile(
        fileName: 'tsundoku-books-$stamp.md',
        bytes: utf8.encode(
          buildSingleFile(entries, now: now, template: template),
        ),
        mimeType: 'text/markdown',
      ),
      MarkdownExportFormat.perBookZip => MarkdownExportFile(
        fileName: 'tsundoku-books-$stamp.zip',
        bytes: buildZip(entries, template: template, images: images),
        mimeType: 'application/zip',
      ),
    };
  }

  /// バックアップと同じ形の表のデータから、1冊ごとの書き出す内容を作る
  static List<MarkdownBookEntry> entriesFromTables(
    Map<String, List<Map<String, Object?>>> tables,
  ) {
    List<Map<String, Object?>> rows(String table) => tables[table] ?? const [];

    final tagsById = {
      for (final row in rows(DatabaseHelper.tagsTable))
        (row['id']! as int): Tag.fromMap(Map<String, dynamic>.from(row)),
    };
    final tagsByBook = <String, List<Tag>>{};
    for (final row in rows(DatabaseHelper.bookTagsTable)) {
      final tag = tagsById[row['tag_id']];
      if (tag != null) {
        (tagsByBook[row['book_id']! as String] ??= []).add(tag);
      }
    }
    final imagesByMemo = <int, List<MemoImage>>{};
    for (final row in rows(DatabaseHelper.memoImagesTable)) {
      final image = MemoImage.fromMap(Map<String, dynamic>.from(row));
      (imagesByMemo[image.memoId] ??= []).add(image);
    }
    final memosByBook = <String, List<BookMemo>>{};
    for (final row in rows(DatabaseHelper.bookMemosTable)) {
      final memo = BookMemo.fromMap(Map<String, dynamic>.from(row));
      final images = (imagesByMemo[memo.id] ?? [])
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      (memosByBook[memo.bookId] ??= []).add(memo.copyWith(images: images));
    }
    final purchasesByBook = <String, List<PurchaseInfo>>{};
    for (final row in rows(DatabaseHelper.purchaseInfoTable)) {
      final purchase = PurchaseInfo.fromMap(Map<String, dynamic>.from(row));
      (purchasesByBook[purchase.bookId] ??= []).add(purchase);
    }
    final historiesByBook = <String, List<ReadingHistory>>{};
    for (final row in rows(DatabaseHelper.readingHistoriesTable)) {
      final history = ReadingHistory.fromMap(Map<String, dynamic>.from(row));
      (historiesByBook[history.bookId] ??= []).add(history);
    }
    final readingDaysByBook = <String, Set<DateTime>>{};
    for (final row in rows(DatabaseHelper.readingLogsTable)) {
      final log = ReadingLog.fromMap(Map<String, dynamic>.from(row));
      if (log.bookId case final bookId?) {
        (readingDaysByBook[bookId] ??= {}).add(
          ReadingLog.normalizeDate(log.date),
        );
      }
    }

    final books =
        rows(DatabaseHelper.tableName)
            .map((row) => Book.fromMap(Map<String, dynamic>.from(row)))
            .toList()
          // アプリの本棚と同じく、新しく登録した本から並べる
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return [
      for (final book in books)
        MarkdownBookEntry(
          book: book,
          tags: (tagsByBook[book.id] ?? [])
            ..sort((a, b) => a.name.compareTo(b.name)),
          memos: (memosByBook[book.id] ?? [])
            ..sort((a, b) => a.createdAt.compareTo(b.createdAt)),
          purchases: (purchasesByBook[book.id] ?? [])
            ..sort(
              (a, b) => (a.purchasedAt ?? DateTime(0)).compareTo(
                b.purchasedAt ?? DateTime(0),
              ),
            ),
          histories: (historiesByBook[book.id] ?? [])
            ..sort(
              (a, b) => (a.startedAt ?? DateTime(0)).compareTo(
                b.startedAt ?? DateTime(0),
              ),
            ),
          readingDays: readingDaysByBook[book.id]?.length ?? 0,
        ),
    ];
  }

  // ---------------------------------------------------------------------------
  // AI 向け: 全ての本を1つのファイルにまとめる
  // ---------------------------------------------------------------------------

  /// 全ての本を1つの Markdown にする（AI に渡す用）
  ///
  /// AI が読み違えにくいよう、表ではなく箇条書きにし、未設定の項目は省く。
  static String buildSingleFile(
    List<MarkdownBookEntry> entries, {
    required DateTime now,
    MarkdownTemplate? template,
  }) {
    final buffer = StringBuffer()
      ..writeln('# 本棚の記録（Tsundoku から書き出し）')
      ..writeln()
      ..writeln('- 書き出した日時: ${formatDate(now)} ${_time(now)}')
      ..writeln('- 冊数: ${_countSummary(entries)}')
      ..writeln(
        '- ステータスの意味: '
        '${ReadingStatus.wishlist.displayName} = 欲しいがまだ買っていない本 / '
        '${ReadingStatus.tsundoku.displayName} = 買ったがまだ読んでいない本 / '
        '${ReadingStatus.reading.displayName} = 読んでいる本 / '
        '${ReadingStatus.completed.displayName} = 読み終えた本',
      )
      ..writeln('- 評価は5段階（数が大きいほど高評価）')
      ..writeln('- 「メモ」は読みながら書き留めたもので、種類（引用・要約・感想など）とページを付けています')
      ..writeln('- 「引用」は本の文をそのまま書き写したもので、> の中が本の文、その後に続く文が自分のコメントです')
      ..writeln('- 「（写真 N枚）」はメモに写真を付けていることを示します（写真はこのファイルには入っていません）');

    for (final entry in entries) {
      if (template != null) {
        // 自分のテンプレートは --- を含むことがあるため、区切りは空行だけにする
        buffer
          ..writeln()
          ..write(
            _ensureTrailingNewline(
              // 1つのファイルには写真を入れないため、写真は参照しない
              renderBook(template, entry, embedImages: false),
            ),
          );
      } else {
        buffer
          ..writeln()
          ..writeln('---')
          ..writeln();
        _writeBookForAi(buffer, entry);
      }
    }
    return _normalizeNewlines(buffer.toString());
  }

  static void _writeBookForAi(StringBuffer buffer, MarkdownBookEntry entry) {
    final book = entry.book;
    buffer
      ..writeln('## ${_singleLine(book.title)}')
      ..writeln();

    void item(String label, String? value) {
      if (value != null && value.isNotEmpty) {
        buffer.writeln('- $label: $value');
      }
    }

    item('著者', _nonEmpty(book.author));
    item('ステータス', book.status.displayName);
    item('評価', book.rating == null ? null : '${book.rating} / 5');
    item(
      'タグ',
      entry.tags.isEmpty ? null : entry.tags.map((t) => t.name).join('、'),
    );
    if (book.isFavorite) {
      buffer.writeln('- お気に入り');
    }
    item('次に読む', book.nextOrder == null ? null : '${book.nextOrder}番目');
    item('総ページ数', book.totalPages == null ? null : '${book.totalPages}ページ');
    if (book.status == ReadingStatus.reading && book.currentPage != null) {
      final percent = book.readingProgressPercent;
      item(
        '読んだページ',
        percent == null
            ? '${book.currentPage}ページ'
            : '${book.currentPage} / ${book.totalPages}ページ（$percent%）',
      );
    }
    item('読んだ期間', _period(book.startedAt, book.completedAt));
    for (final history in entry.histories) {
      item('前回の読書', _period(history.startedAt, history.completedAt));
    }
    item(
      '読書カレンダーに記録した日数',
      entry.readingDays == 0 ? null : '${entry.readingDays}日',
    );
    item('登録日', formatDate(book.createdAt));
    item('定価', book.price == null ? null : formatYen(book.price!));
    item('ISBN', _nonEmpty(book.isbn));
    if (entry.purchases.isNotEmpty) {
      buffer.writeln('- 購入情報:');
      for (final purchase in entry.purchases) {
        buffer.writeln('  - ${_purchaseSummary(purchase)}');
      }
    }
    if (_nonEmpty(book.memo) case final memo?) {
      buffer.writeln('- ひとことメモ: ${_singleLine(memo)}');
    }

    if (entry.memos.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln('### メモ');
      for (final memo in entry.memos) {
        buffer
          ..writeln()
          ..writeln('#### ${_memoHeading(memo)}')
          ..writeln()
          ..writeln(_memoSection(memo, embedImages: false));
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Obsidian 向け: 1冊1ファイル
  // ---------------------------------------------------------------------------

  /// 1冊ずつの Markdown を ZIP にまとめる（Obsidian などのメモアプリ用）
  ///
  /// メモの写真は [images]（ファイル名と中身）を books/images/ に入れ、
  /// ノートから `![](images/…)` で参照する（Obsidian で表示できる）。
  static Uint8List buildZip(
    List<MarkdownBookEntry> entries, {
    MarkdownTemplate? template,
    Map<String, Uint8List> images = const {},
  }) {
    final archive = Archive();
    for (final MapEntry(key: name, value: content) in buildPerBookFiles(
      entries,
      template: template,
    ).entries) {
      archive.addFile(ArchiveFile.string('books/$name', content));
    }
    for (final MapEntry(key: name, value: bytes) in images.entries) {
      archive.addFile(
        ArchiveFile.noCompress(
          'books/$imagesFolder/$name',
          bytes.length,
          bytes,
        ),
      );
    }
    return ZipEncoder().encodeBytes(archive);
  }

  /// 1冊1ファイルの ZIP の中で、写真を入れるフォルダ（ノートからの相対パス）
  static const imagesFolder = 'images';

  /// 書き出す本のメモに付いている写真のファイル名
  static Set<String> imageFileNames(List<MarkdownBookEntry> entries) => {
    for (final entry in entries)
      for (final memo in entry.memos)
        for (final image in memo.images) image.fileName,
  };

  /// 1冊ずつの Markdown を作る（キーはファイル名）
  static Map<String, String> buildPerBookFiles(
    List<MarkdownBookEntry> entries, {
    MarkdownTemplate? template,
  }) {
    final files = <String, String>{};
    final usedNames = <String>{};
    for (final entry in entries) {
      final base = safeFileName(entry.book.title);
      var name = '$base.md';
      var suffix = 2;
      // 同じ名前があれば「_2」「_3」と番号を付ける（大文字・小文字は同じとみなす）
      while (usedNames.contains(name.toLowerCase())) {
        name = '${base}_$suffix.md';
        suffix++;
      }
      usedNames.add(name.toLowerCase());
      files[name] = template == null
          ? buildBookNote(entry)
          : _normalizeNewlines(
              _ensureTrailingNewline(renderBook(template, entry)),
            );
    }
    return files;
  }

  /// 1冊分の Markdown（Obsidian の Properties になる YAML フロントマター付き）
  static String buildBookNote(MarkdownBookEntry entry) {
    final book = entry.book;
    final buffer = StringBuffer()..writeln('---');

    void prop(String key, Object? value) {
      switch (value) {
        case null:
          return;
        case String() when value.isEmpty:
          return;
        case String():
          buffer.writeln('$key: ${_yamlString(value)}');
        default:
          buffer.writeln('$key: $value');
      }
    }

    void listProp(String key, Iterable<String> values) {
      final items = values.toSet().toList();
      if (items.isEmpty) {
        return;
      }
      buffer.writeln('$key:');
      for (final value in items) {
        buffer.writeln('  - ${_yamlString(value)}');
      }
    }

    prop('title', _singleLine(book.title));
    prop('author', _nonEmpty(book.author));
    prop('isbn', _nonEmpty(book.isbn));
    prop('status', book.status.displayName);
    // 日付は Obsidian が日付の型と認識するよう、引用符を付けずに書く
    void dateProp(String key, DateTime? date) {
      if (date != null) {
        buffer.writeln('$key: ${_isoDate(date)}');
      }
    }

    dateProp('created_at', book.createdAt);
    dateProp('started_at', book.startedAt);
    dateProp('completed_at', book.completedAt);
    prop('rating', book.rating);
    prop('price', book.price);
    prop('total_pages', book.totalPages);
    if (book.status == ReadingStatus.reading) {
      prop('current_page', book.currentPage);
    }
    if (book.isFavorite) {
      prop('favorite', true);
    }
    prop('next_order', book.nextOrder);
    listProp('formats', entry.purchases.map((p) => p.format.displayName));
    listProp('platforms', entry.purchases.map((p) => p.platformLabel).nonNulls);
    prop('cover_url', _nonEmpty(book.coverUrl));
    listProp('tags', [
      'book',
      _obsidianTag(book.status.displayName),
      for (final tag in entry.tags) _obsidianTag(tag.name),
    ]);
    buffer
      ..writeln('---')
      ..writeln()
      ..writeln('# ${_singleLine(book.title)}')
      ..writeln()
      ..writeln('## 書籍情報')
      ..writeln()
      ..writeln('| 項目 | 内容 |')
      ..writeln('|------|------|');

    void row(String label, String? value) {
      if (value != null && value.isNotEmpty) {
        buffer.writeln('| $label | ${_tableCell(value)} |');
      }
    }

    row('著者', _nonEmpty(book.author));
    row('ISBN', _nonEmpty(book.isbn));
    row('ステータス', book.status.displayName);
    row('登録日', formatDate(book.createdAt));
    row('読書開始日', book.startedAt == null ? null : formatDate(book.startedAt!));
    row('読了日', book.completedAt == null ? null : formatDate(book.completedAt!));
    row('評価', book.rating == null ? null : _stars(book.rating!));
    row('定価', book.price == null ? null : formatYen(book.price!));
    row('次に読む', book.nextOrder == null ? null : '${book.nextOrder}番目');
    row('総ページ数', book.totalPages == null ? null : '${book.totalPages}ページ');
    if (book.status == ReadingStatus.reading && book.currentPage != null) {
      row('読んだページ', '${book.currentPage}ページ');
    }
    row(
      'タグ',
      entry.tags.isEmpty ? null : entry.tags.map((t) => t.name).join('、'),
    );
    row('読書カレンダーの記録', entry.readingDays == 0 ? null : '${entry.readingDays}日');
    row('ひとことメモ', _nonEmpty(book.memo));

    if (entry.purchases.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln('## 購入情報')
        ..writeln()
        ..writeln('| 形態 | 購入先 | 読み放題 | 購入日 | 支払額 | メモ |')
        ..writeln('|------|--------|----------|--------|--------|------|');
      for (final purchase in entry.purchases) {
        final cells = [
          purchase.format.displayName,
          purchase.platformLabel ?? '-',
          purchase.subscription.isSubscription
              ? purchase.subscription.displayName
              : '-',
          purchase.purchasedAt == null
              ? '-'
              : formatDate(purchase.purchasedAt!),
          purchase.price == null ? '-' : formatYen(purchase.price!),
          _nonEmpty(purchase.note) ?? '-',
        ].map(_tableCell);
        buffer.writeln('| ${cells.join(' | ')} |');
      }
    }

    if (entry.histories.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln('## 読書履歴')
        ..writeln()
        ..writeln('| # | 読書開始日 | 読了日 |')
        ..writeln('|---|-----------|--------|');
      final periods = [
        for (final history in entry.histories)
          (history.startedAt, history.completedAt),
        (book.startedAt, book.completedAt),
      ];
      for (final (index, (started, completed)) in periods.indexed) {
        buffer.writeln(
          '| ${index + 1} | ${started == null ? '-' : formatDate(started)} '
          '| ${completed == null ? '-' : formatDate(completed)} |',
        );
      }
    }

    if (entry.memos.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln('## アプリのメモ');
      for (final memo in entry.memos) {
        buffer
          ..writeln()
          ..writeln('### ${_memoHeading(memo)}')
          ..writeln()
          ..writeln(_memoSection(memo, embedImages: true));
      }
    }
    return _normalizeNewlines(buffer.toString());
  }

  // ---------------------------------------------------------------------------
  // 自分のテンプレート
  // ---------------------------------------------------------------------------

  /// 1冊分をテンプレートで書く
  ///
  /// [embedImages] が true なら、メモの写真を `![](images/…)` で参照する（1冊1ファイルの ZIP）。
  static String renderBook(
    MarkdownTemplate template,
    MarkdownBookEntry entry, {
    bool embedImages = true,
  }) {
    return template.render(templateContext(entry, embedImages: embedImages));
  }

  /// テンプレートに渡す1冊分の値
  ///
  /// 未設定の項目は null にする（`{{#name}}…{{/name}}` で「あるときだけ」書けるように）。
  /// 項目の一覧は [MarkdownTemplateFields] にまとめている。
  static Map<String, Object?> templateContext(
    MarkdownBookEntry entry, {
    bool embedImages = true,
  }) {
    final book = entry.book;
    String? date(DateTime? value) => value == null ? null : _isoDate(value);
    final isReading = book.status == ReadingStatus.reading;
    return {
      'title': _singleLine(book.title),
      'author': _nonEmpty(book.author),
      'publisher': _nonEmpty(book.publisher),
      'isbn': _nonEmpty(book.isbn),
      'status': book.status.displayName,
      'rating': book.rating,
      'stars': book.rating == null ? null : _stars(book.rating!),
      'price': book.price == null ? null : formatYen(book.price!),
      'total_pages': book.totalPages,
      'current_page': isReading ? book.currentPage : null,
      'progress': isReading ? book.readingProgressPercent : null,
      'favorite': book.isFavorite,
      'next_order': book.nextOrder,
      'cover_url': _nonEmpty(book.coverUrl),
      'created_at': date(book.createdAt),
      'started_at': date(book.startedAt),
      'completed_at': date(book.completedAt),
      'reading_days': entry.readingDays == 0 ? null : entry.readingDays,
      'note': _nonEmpty(book.memo),
      'tags': [
        for (final tag in entry.tags)
          {'name': tag.name, 'tag': _obsidianTag(tag.name)},
      ],
      'memos': [
        for (final memo in entry.memos)
          {
            'type': memo.type.displayName,
            'content': memo.content.trim(),
            'page': memo.page,
            'section': _nonEmpty(memo.section),
            'created_at': date(memo.createdAt),
            'done': memo.isCompleted,
            'comment': memo.type == MemoType.quote
                ? _nonEmpty(memo.comment)
                : null,
            'quote': memo.type == MemoType.quote,
            'quote_block':
                memo.type == MemoType.quote && memo.content.trim().isNotEmpty
                ? _quoteBlock(memo)
                : null,
            'images': embedImages && memo.images.isNotEmpty
                ? _imageLinks(memo)
                : null,
            'image_count': memo.images.isEmpty ? null : memo.images.length,
          },
      ],
      'purchases': [
        for (final purchase in entry.purchases)
          {
            'format': purchase.format.displayName,
            'platform': purchase.platformLabel,
            'subscription': purchase.subscription.isSubscription
                ? purchase.subscription.displayName
                : null,
            'purchased_at': date(purchase.purchasedAt),
            'price': purchase.price == null ? null : formatYen(purchase.price!),
            'note': _nonEmpty(purchase.note),
          },
      ],
      'histories': [
        for (final history in entry.histories)
          {
            'started_at': date(history.startedAt),
            'completed_at': date(history.completedAt),
          },
      ],
    };
  }

  /// 「標準のテンプレートを入れる」で入れるテンプレート（Obsidian 向けのノート）
  static const defaultTemplate = '''---
title: "{{title}}"
{{#author}}
author: "{{author}}"
{{/author}}
status: "{{status}}"
created_at: {{created_at}}
{{#started_at}}
started_at: {{started_at}}
{{/started_at}}
{{#completed_at}}
completed_at: {{completed_at}}
{{/completed_at}}
{{#rating}}
rating: {{rating}}
{{/rating}}
{{#total_pages}}
total_pages: {{total_pages}}
{{/total_pages}}
tags:
  - book
{{#tags}}
  - {{tag}}
{{/tags}}
---

# {{title}}

{{#author}}
- 著者: {{author}}
{{/author}}
- ステータス: {{status}}
{{#stars}}
- 評価: {{stars}}
{{/stars}}
{{#progress}}
- 進み具合: {{current_page}} / {{total_pages}}ページ（{{progress}}%）
{{/progress}}
{{#purchases}}
- 購入: {{format}}{{#platform}}・{{platform}}{{/platform}}{{#purchased_at}}・{{purchased_at}}{{/purchased_at}}{{#price}}・{{price}}{{/price}}
{{/purchases}}
{{#memos}}

## {{type}}{{^quote}}{{#page}}（p.{{page}}）{{/page}}{{/quote}}

{{#quote}}
{{quote_block}}
{{/quote}}
{{^quote}}
{{content}}
{{/quote}}
{{#comment}}

{{comment}}
{{/comment}}
{{#images}}

{{images}}
{{/images}}
{{/memos}}
''';

  /// ファイル名に使えない文字を「_」にする（空や長すぎる名前も直す）
  static String safeFileName(String title) {
    var name = _singleLine(title)
        .replaceAll(RegExp(r'[/\\:*?"<>|#^\[\]]'), '_')
        .trim();
    // 「.」で始まると隠しファイルになるため
    name = name.replaceFirst(RegExp(r'^\.+'), '');
    if (name.isEmpty) {
      name = 'untitled';
    }
    // 長すぎるファイル名は端末やZIPで扱えないことがあるため短くする
    const maxLength = 80;
    if (name.runes.length > maxLength) {
      name = String.fromCharCodes(name.runes.take(maxLength)).trim();
    }
    return name;
  }

  // ---------------------------------------------------------------------------
  // 共通の小さな処理
  // ---------------------------------------------------------------------------

  static String _countSummary(List<MarkdownBookEntry> entries) {
    final counts = {
      for (final status in ReadingStatus.values)
        status: entries.where((e) => e.book.status == status).length,
    };
    final detail = [
      for (final MapEntry(key: status, value: count) in counts.entries)
        if (count > 0) '${status.displayName} $count',
    ].join('・');
    return detail.isEmpty
        ? '${entries.length}冊'
        : '${entries.length}冊（$detail）';
  }

  static String _memoHeading(BookMemo memo) {
    // 引用のページ・章は、引用の最後に「― p.123（第3章）」の形で書くため見出しには入れない
    final isQuote = memo.type == MemoType.quote;
    final parts = [
      if (!isQuote && memo.page != null) 'p.${memo.page}',
      if (!isQuote)
        if (_nonEmpty(memo.section) case final section?) _singleLine(section),
      formatDate(memo.createdAt),
    ];
    final done = switch (memo.isCompleted) {
      true => '（済）',
      false => '（未）',
      null => '',
    };
    return '${memo.type.displayName}$done（${parts.join('・')}）';
  }

  /// メモの本文と写真
  ///
  /// 引用は > の引用とコメントにする。写真は [embedImages] なら `![](images/…)` で参照し、
  /// そうでなければ枚数だけを書く（写真を付けていれば本文は空のこともある）。
  static String _memoSection(BookMemo memo, {required bool embedImages}) {
    final content = memo.content.trim();
    final comment = memo.type == MemoType.quote
        ? _nonEmpty(memo.comment)
        : null;
    return [
      if (content.isNotEmpty)
        memo.type == MemoType.quote ? _quoteBlock(memo) : content,
      if (comment != null) _normalizeNewlines(comment),
      if (memo.images.isNotEmpty)
        embedImages ? _imageLinks(memo) : '（写真 ${memo.images.length}枚）',
    ].join('\n\n');
  }

  /// 写真を参照する Markdown（1枚1行）
  static String _imageLinks(BookMemo memo) =>
      [for (final image in memo.images) '![]($imagesFolder/${image.fileName})']
          .join('\n');

  /// 引用文を > の引用にし、ページ・章があれば「― p.123（第3章）」を続ける
  static String _quoteBlock(BookMemo memo) {
    final lines = [
      for (final line in _normalizeNewlines(memo.content.trim()).split('\n'))
        line.trim().isEmpty ? '>' : '> ${line.trimRight()}',
    ];
    final section = _nonEmpty(memo.section) == null
        ? null
        : _singleLine(memo.section!);
    final source = switch ((memo.page, section)) {
      (final int page, final String section) => 'p.$page（$section）',
      (final int page, null) => 'p.$page',
      (null, final String section) => section,
      (null, null) => null,
    };
    if (source != null) {
      lines
        ..add('>')
        ..add('> ― $source');
    }
    return lines.join('\n');
  }

  static String _purchaseSummary(PurchaseInfo purchase) {
    return [
      purchase.format.displayName,
      ?purchase.platformLabel,
      if (purchase.subscription.isSubscription)
        '読み放題（${purchase.subscription.displayName}）',
      if (purchase.purchasedAt != null) formatDate(purchase.purchasedAt!),
      if (purchase.price != null) formatYen(purchase.price!),
      if (_nonEmpty(purchase.note) case final note?) _singleLine(note),
    ].join('・');
  }

  static String? _period(DateTime? started, DateTime? completed) {
    if (started == null && completed == null) {
      return null;
    }
    final from = started == null ? '?' : formatDate(started);
    return completed == null ? '$from 〜' : '$from 〜 ${formatDate(completed)}';
  }

  static String _stars(int rating) =>
      '${'★' * rating}${'☆' * (5 - rating).clamp(0, 5)}';

  static String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static String _time(DateTime date) =>
      '${date.hour.toString().padLeft(2, '0')}:'
      '${date.minute.toString().padLeft(2, '0')}';

  static String _fileStamp(DateTime now) =>
      '${_isoDate(now).replaceAll('-', '')}-'
      '${_time(now).replaceAll(':', '')}';

  static String? _nonEmpty(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  static String _singleLine(String value) =>
      value.replaceAll(RegExp(r'\s*[\r\n]+\s*'), ' ').trim();

  /// YAML の文字列（常にダブルクォートで囲み、特別な文字をエスケープする）
  static String _yamlString(String value) {
    final escaped = _singleLine(value)
        .replaceAll(r'\', r'\\')
        .replaceAll('"', r'\"');
    return '"$escaped"';
  }

  /// Obsidian のタグに使えない文字（空白や記号）を「_」にする
  static String _obsidianTag(String name) {
    final tag = name.trim().replaceAll(RegExp(r'[\s#,.;:!?"()\[\]{}<>]+'), '_');
    return tag.isEmpty ? '_' : tag;
  }

  static String _tableCell(String value) =>
      _singleLine(value).replaceAll('|', r'\|');

  static String _ensureTrailingNewline(String value) =>
      value.endsWith('\n') ? value : '$value\n';

  static String _normalizeNewlines(String value) =>
      value.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
}

/// テンプレートで使える項目
class MarkdownTemplateField {
  const MarkdownTemplateField(this.name, {this.children = const []});

  final String name;

  /// くり返しの中で使える項目（一覧の項目のときだけ）
  final List<MarkdownTemplateField> children;

  bool get isList => children.isNotEmpty;
}

/// テンプレートで使える項目の一覧（[MarkdownExportService.templateContext] と合わせる）
abstract final class MarkdownTemplateFields {
  static const all = [
    MarkdownTemplateField('title'),
    MarkdownTemplateField('author'),
    MarkdownTemplateField('publisher'),
    MarkdownTemplateField('isbn'),
    MarkdownTemplateField('status'),
    MarkdownTemplateField('rating'),
    MarkdownTemplateField('stars'),
    MarkdownTemplateField('price'),
    MarkdownTemplateField('total_pages'),
    MarkdownTemplateField('current_page'),
    MarkdownTemplateField('progress'),
    MarkdownTemplateField('favorite'),
    MarkdownTemplateField('next_order'),
    MarkdownTemplateField('cover_url'),
    MarkdownTemplateField('created_at'),
    MarkdownTemplateField('started_at'),
    MarkdownTemplateField('completed_at'),
    MarkdownTemplateField('reading_days'),
    MarkdownTemplateField('note'),
    MarkdownTemplateField(
      'tags',
      children: [MarkdownTemplateField('name'), MarkdownTemplateField('tag')],
    ),
    MarkdownTemplateField(
      'memos',
      children: [
        MarkdownTemplateField('type'),
        MarkdownTemplateField('content'),
        MarkdownTemplateField('page'),
        MarkdownTemplateField('section'),
        MarkdownTemplateField('created_at'),
        MarkdownTemplateField('done'),
        MarkdownTemplateField('comment'),
        MarkdownTemplateField('quote'),
        MarkdownTemplateField('quote_block'),
        MarkdownTemplateField('images'),
        MarkdownTemplateField('image_count'),
      ],
    ),
    MarkdownTemplateField(
      'purchases',
      children: [
        MarkdownTemplateField('format'),
        MarkdownTemplateField('platform'),
        MarkdownTemplateField('subscription'),
        MarkdownTemplateField('purchased_at'),
        MarkdownTemplateField('price'),
        MarkdownTemplateField('note'),
      ],
    ),
    MarkdownTemplateField(
      'histories',
      children: [
        MarkdownTemplateField('started_at'),
        MarkdownTemplateField('completed_at'),
      ],
    ),
  ];

  /// テンプレートで使える全ての項目名（くり返しの中の項目も含む）
  static final Set<String> names = {
    for (final field in all) ...[
      field.name,
      for (final child in field.children) child.name,
    ],
  };
}
