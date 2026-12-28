import 'package:book_manager/models/book.dart';
import 'package:book_manager/utils/auto_reading_log.dart';
import 'package:flutter_test/flutter_test.dart';

final _today = DateTime(2026, 12, 18, 21, 30);
final _todayDay = DateTime(2026, 12, 18);

Book _book({
  ReadingStatus status = ReadingStatus.reading,
  DateTime? startedAt,
  DateTime? completedAt,
  int? currentPage,
  int? totalPages = 300,
  String title = 'こころ',
  int? price,
  int? rating,
}) {
  return Book(
    id: 'x',
    title: title,
    author: '',
    status: status,
    createdAt: DateTime(2026),
    startedAt: startedAt,
    completedAt: completedAt,
    currentPage: currentPage,
    totalPages: totalPages,
    price: price,
    rating: rating,
  );
}

AutoReadingLogChanges _changes(
  Book before,
  Book after, {
  bool isReRead = false,
}) => autoReadingLogChanges(before, after, today: _today, isReRead: isReRead);

void main() {
  final started = DateTime(2026, 12, 1, 8);

  group('読んだページ', () {
    test('読書中のままページを増やしたら今日', () {
      final before = _book(startedAt: started, currentPage: 10);
      expect(
        _changes(before, before.copyWith(currentPage: 50)),
        AutoReadingLogChanges(add: {_todayDay}, pages: {_todayDay: 40}),
      );
    });

    test('未入力から入れたのも増やしたとみなす', () {
      final before = _book(startedAt: started);
      expect(_changes(before, before.copyWith(currentPage: 1)).add, {
        _todayDay,
      });
    });

    test('減らした・同じなら付けない（入力の直し）。減らした分は今日のページ数から引く', () {
      final before = _book(startedAt: started, currentPage: 50);
      expect(
        _changes(before, before.copyWith(currentPage: 40)),
        AutoReadingLogChanges(pages: {_todayDay: -10}),
      );
      expect(
        _changes(before, before.copyWith(currentPage: 50)).isEmpty,
        isTrue,
      );
      expect(
        _changes(before, before.copyWith(currentPage: null)).isEmpty,
        isTrue,
      );
    });
  });

  group('読んだページが空だった本に初めて入れたページ', () {
    test('前から読んでいた本では数えない（いつ読んだ分か分からない）', () {
      final before = _book(startedAt: started);
      expect(
        _changes(before, before.copyWith(currentPage: 150)),
        AutoReadingLogChanges(add: {_todayDay}),
      );
    });

    test('今日読み始めた本では数える', () {
      final before = _book(startedAt: DateTime(2026, 12, 18, 8));
      expect(_changes(before, before.copyWith(currentPage: 40)).pages, {
        _todayDay: 40,
      });
      // 入力を消したら、数えた分を戻す
      final entered = before.copyWith(currentPage: 40);
      expect(_changes(entered, before).pages, {_todayDay: -40});
    });

    test('読了にしたときも、読了日に読み始めた本だけ全てのページを数える', () {
      Map<DateTime, int> pagesOf(DateTime startedAt) {
        final before = _book(startedAt: startedAt);
        return _changes(
          before,
          before.copyWith(
            status: ReadingStatus.completed,
            completedAt: _today,
            currentPage: 300,
          ),
        ).pages;
      }

      expect(pagesOf(DateTime(2026, 12, 18, 8)), {_todayDay: 300});
      expect(pagesOf(started), isEmpty);
    });
  });

  group('ステータス', () {
    test('積読から読書中にしたら読書開始日（時刻は切り捨て）', () {
      final before = _book(status: ReadingStatus.tsundoku);
      final after = before.copyWith(
        status: ReadingStatus.reading,
        startedAt: started,
      );
      expect(
        _changes(before, after),
        AutoReadingLogChanges(add: {DateTime(2026, 12)}),
      );
    });

    test('読書開始日が無ければ今日', () {
      final before = _book(status: ReadingStatus.tsundoku);
      expect(
        _changes(before, before.copyWith(status: ReadingStatus.reading)).add,
        {_todayDay},
      );
    });

    test('読書中から読了にしたら読了日だけ（過去の日付なら今日ではない）。読書開始日の記録は残す', () {
      final before = _book(startedAt: started, currentPage: 100);
      final after = before.copyWith(
        status: ReadingStatus.completed,
        completedAt: DateTime(2026, 12, 10),
        currentPage: 300,
      );
      expect(
        _changes(before, after),
        AutoReadingLogChanges(
          add: {DateTime(2026, 12, 10)},
          pages: {DateTime(2026, 12, 10): 200},
        ),
      );
    });

    test('読了から積読に戻したら、読了日と読書開始日の自動の記録を消す', () {
      final before = _book(
        status: ReadingStatus.completed,
        startedAt: started,
        completedAt: DateTime(2026, 12, 10),
      );
      final after = before.copyWith(
        status: ReadingStatus.tsundoku,
        startedAt: null,
        completedAt: null,
      );
      expect(
        _changes(before, after),
        AutoReadingLogChanges(remove: {DateTime(2026, 12, 10)}),
      );
    });

    test('読書中から積読に戻したら、読書開始日の自動の記録を消す', () {
      final before = _book(startedAt: started);
      final after = before.copyWith(
        status: ReadingStatus.tsundoku,
        startedAt: null,
      );
      expect(
        _changes(before, after),
        AutoReadingLogChanges(remove: {DateTime(2026, 12)}),
      );
    });

    test('読了から読書中に戻したら、読了日の記録は消し、読書開始日に付ける', () {
      final before = _book(
        status: ReadingStatus.completed,
        startedAt: started,
        completedAt: DateTime(2026, 12, 10),
      );
      final after = before.copyWith(
        status: ReadingStatus.reading,
        completedAt: null,
      );
      expect(
        _changes(before, after),
        AutoReadingLogChanges(
          add: {DateTime(2026, 12)},
          remove: {DateTime(2026, 12, 10)},
        ),
      );
    });

    test('もう一度読むは前回の読了の記録を消さず、新しい読書開始日に付ける', () {
      final before = _book(
        status: ReadingStatus.completed,
        startedAt: started,
        completedAt: DateTime(2026, 12, 10),
        currentPage: 300,
      );
      final after = before.copyWith(
        status: ReadingStatus.reading,
        startedAt: _today,
        completedAt: null,
        currentPage: null,
      );
      expect(
        _changes(before, after, isReRead: true),
        AutoReadingLogChanges(add: {_todayDay}),
      );
    });

    test('もう一度読むで読んだページが空に戻っても、ページ数は引かない', () {
      final before = _book(
        status: ReadingStatus.completed,
        startedAt: _today,
        completedAt: _today,
        currentPage: 300,
      );
      final after = before.copyWith(
        status: ReadingStatus.reading,
        completedAt: null,
        currentPage: null,
      );
      expect(_changes(before, after, isReRead: true).pages, isEmpty);
    });

    test('読了のまま総ページ数を直しても、読んだページ数は変えない', () {
      final before = _book(
        status: ReadingStatus.completed,
        startedAt: started,
        completedAt: _today,
        currentPage: 300,
      );
      expect(
        _changes(
          before,
          before.copyWith(totalPages: 320, currentPage: 320),
        ).isEmpty,
        isTrue,
      );
    });

    test('未購入から積読（購入した）では付けない', () {
      final before = _book(status: ReadingStatus.wishlist, totalPages: null);
      expect(
        _changes(
          before,
          before.copyWith(status: ReadingStatus.tsundoku),
        ).isEmpty,
        isTrue,
      );
    });
  });

  group('日付の変更', () {
    test('読書中のまま読書開始日を変えたら、前の日の自動の記録を消して新しい日に付ける', () {
      final before = _book(startedAt: started);
      expect(
        _changes(before, before.copyWith(startedAt: DateTime(2026, 11, 28))),
        AutoReadingLogChanges(
          add: {DateTime(2026, 11, 28)},
          removeIfNoPages: {DateTime(2026, 12)},
        ),
      );
    });

    test('読了のまま読了日を変えたら、前の日の自動の記録を消して新しい日に付ける', () {
      final before = _book(
        status: ReadingStatus.completed,
        startedAt: started,
        completedAt: DateTime(2026, 12, 10),
      );
      expect(
        _changes(before, before.copyWith(completedAt: DateTime(2026, 12, 12))),
        AutoReadingLogChanges(
          add: {DateTime(2026, 12, 12)},
          remove: {DateTime(2026, 12, 10)},
          movePages: (from: DateTime(2026, 12, 10), to: DateTime(2026, 12, 12)),
        ),
      );
    });

    test('同じ日の中で時刻だけ変わったのは変更とみなさない', () {
      final before = _book(startedAt: started);
      expect(
        _changes(
          before,
          before.copyWith(startedAt: DateTime(2026, 12, 1, 22)),
        ).isEmpty,
        isTrue,
      );
    });

    test('付ける日と消す日が重なったら消さない', () {
      // 読書開始日を今日から別の日に変え、同時にページも増やした
      final before = _book(startedAt: _today, currentPage: 10);
      final after = before.copyWith(
        startedAt: DateTime(2026, 12, 2),
        currentPage: 20,
      );
      expect(
        _changes(before, after),
        AutoReadingLogChanges(
          add: {_todayDay, DateTime(2026, 12, 2)},
          pages: {_todayDay: 10},
        ),
      );
    });
  });

  test('読んだかどうかが分からない項目の変更では付けない', () {
    final before = _book(startedAt: started, currentPage: 10);
    final after = before.copyWith(
      title: '別のタイトル',
      price: 990,
      rating: 4,
      totalPages: 400,
    );
    expect(_changes(before, after).isEmpty, isTrue);
  });
}
