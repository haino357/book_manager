import 'package:book_manager/models/book.dart';
import 'package:book_manager/utils/home_widget_data.dart';
import 'package:flutter_test/flutter_test.dart';

Book _book(
  String id, {
  ReadingStatus status = ReadingStatus.reading,
  DateTime? startedAt,
  DateTime? createdAt,
  int? currentPage,
  int? totalPages,
  String author = '夏目漱石',
  String? coverUrl,
}) => Book(
  id: id,
  title: '本$id',
  author: author,
  status: status,
  createdAt: createdAt ?? DateTime(2026),
  startedAt: startedAt,
  currentPage: currentPage,
  totalPages: totalPages,
  coverUrl: coverUrl,
);

void main() {
  group('pickWidgetBook', () {
    test('読書中の本のうち、読み始めた日が新しい本を選ぶ', () {
      final book = pickWidgetBook([
        _book('a', startedAt: DateTime(2026, 12)),
        _book('b', startedAt: DateTime(2026, 12, 10)),
        _book(
          'c',
          status: ReadingStatus.tsundoku,
          startedAt: DateTime(2026, 12, 18),
        ),
      ]);
      expect(book?.id, 'b');
    });

    test('読み始めた日が同じ・無ければ、登録が新しい本を選ぶ', () {
      final book = pickWidgetBook([
        _book('a', createdAt: DateTime(2026, 3)),
        _book('b', createdAt: DateTime(2026, 5)),
      ]);
      expect(book?.id, 'b');
    });

    test('読書中の本が無ければ null', () {
      expect(
        pickWidgetBook([_book('a', status: ReadingStatus.completed)]),
        isNull,
      );
    });
  });

  test('最後に読んだ日は、今日以前で一番新しい日（未来の記録は除く）', () {
    final today = DateTime(2026, 12, 19, 22);
    expect(
      lastReadDateOf([
        DateTime(2026, 12, 17),
        DateTime(2026, 12, 19),
        DateTime(2026, 12, 25),
      ], today: today),
      DateTime(2026, 12, 19),
    );
    expect(lastReadDateOf([], today: today), isNull);
  });

  group('buildHomeWidgetData', () {
    test('本・進み具合・連続読書日数をまとめ、ウィジェットに保存する値にする', () {
      final data = buildHomeWidgetData(
        books: [
          _book(
            'a',
            currentPage: 120,
            totalPages: 320,
            coverUrl: 'https://x/c.jpg',
          ),
        ],
        streakDays: 12,
        lastReadDate: DateTime(2026, 12, 9),
      );
      expect(data.toWidgetMap(), {
        'book_id': 'a',
        'book_title': '本a',
        'book_author': '夏目漱石',
        'book_progress_text': '120 / 320ページ（37%）',
        'book_progress_percent': 37,
        'streak_days': 12,
        'last_read_date': '2026-12-09',
      });
      expect(data.coverUrl, 'https://x/c.jpg');
    });

    test('総ページ数があれば、まだ読んでいなくても 0% と出す（本の詳細画面と同じ）', () {
      final data = buildHomeWidgetData(
        books: [_book('a', totalPages: 320)],
        streakDays: 0,
      );
      expect(data.progressText, '0 / 320ページ（0%）');
      expect(data.progressPercent, 0);
    });

    test('総ページ数が無ければバーは出さず、読んだページだけ出す', () {
      final data = buildHomeWidgetData(
        books: [_book('a', currentPage: 50)],
        streakDays: 0,
      );
      expect(data.progressText, '50ページまで読みました');
      expect(data.progressPercent, isNull);
    });

    test('読書中の本も記録も無ければ、空の値で保存する（著者・表紙が空の本も同じ）', () {
      final data = buildHomeWidgetData(books: [], streakDays: 0);
      expect(data.toWidgetMap(), {
        'book_id': '',
        'book_title': '',
        'book_author': '',
        'book_progress_text': '',
        'book_progress_percent': -1,
        'streak_days': 0,
        'last_read_date': '',
      });
      final noAuthor = buildHomeWidgetData(
        books: [_book('a', author: '', coverUrl: '')],
        streakDays: 0,
      );
      expect(noAuthor.author, isNull);
      expect(noAuthor.coverUrl, isNull);
    });
  });
}
