import 'package:book_manager/models/book.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final createdAt = DateTime.fromMillisecondsSinceEpoch(1700000000000);

  Book buildBook({int? rating}) {
    return Book(
      id: 'id-1',
      title: 'タイトル',
      author: '著者',
      status: ReadingStatus.completed,
      createdAt: createdAt,
      rating: rating,
    );
  }

  group('Book.rating', () {
    test('toMap / fromMap で評価が往復する', () {
      final book = buildBook(rating: 4);
      final restored = Book.fromMap(book.toMap());
      expect(book.toMap()['rating'], 4);
      expect(restored.rating, 4);
    });

    test('rating カラムが無い（null）場合は未評価になる', () {
      final map = buildBook().toMap()..remove('rating');
      expect(Book.fromMap(map).rating, isNull);
    });

    test('copyWith で評価を変更・維持・クリアできる', () {
      final book = buildBook(rating: 3);
      expect(book.copyWith(rating: 5).rating, 5);
      expect(book.copyWith(title: '別タイトル').rating, 3);
      expect(book.copyWith(rating: null).rating, isNull);
    });

    test('範囲外の評価は assert で弾かれる', () {
      expect(() => buildBook(rating: 0), throwsAssertionError);
      expect(() => buildBook(rating: 6), throwsAssertionError);
    });
  });

  group('Book.price', () {
    test('toMap / fromMap で価格が往復する', () {
      final book = buildBook().copyWith(price: 1980);
      expect(book.toMap()['price'], 1980);
      expect(Book.fromMap(book.toMap()).price, 1980);
    });

    test('price カラムが無い（null）場合は未入力になる', () {
      final map = buildBook().toMap()..remove('price');
      expect(Book.fromMap(map).price, isNull);
    });

    test('copyWith で価格を変更・維持・クリアできる', () {
      final book = buildBook().copyWith(price: 1000);
      expect(book.copyWith(price: 0).price, 0);
      expect(book.copyWith(title: '別タイトル').price, 1000);
      expect(book.copyWith(price: null).price, isNull);
    });

    test('負の価格は assert で弾かれる', () {
      expect(() => buildBook().copyWith(price: -1), throwsAssertionError);
    });
  });

  group('ReadingStatus', () {
    test('既存ステータスのDB値は変えず、積読は 3 を使う', () {
      expect(ReadingStatus.wishlist.value, 0);
      expect(ReadingStatus.reading.value, 1);
      expect(ReadingStatus.completed.value, 2);
      expect(ReadingStatus.tsundoku.value, 3);
    });

    test('全てのステータスが DB 値から復元できる', () {
      for (final status in ReadingStatus.values) {
        expect(ReadingStatusExtension.fromValue(status.value), status);
      }
    });

    test('未購入 → 積読 → 読書中 → 読了 の順に並ぶ', () {
      expect(ReadingStatus.values.map((s) => s.displayName), [
        '未購入',
        '積読',
        '読書中',
        '読了',
      ]);
    });

    test('未購入・積読は読み始めていない扱い', () {
      expect(ReadingStatus.wishlist.isNotStarted, isTrue);
      expect(ReadingStatus.tsundoku.isNotStarted, isTrue);
      expect(ReadingStatus.reading.isNotStarted, isFalse);
      expect(ReadingStatus.completed.isNotStarted, isFalse);
    });
  });

  group('Book.isFavorite', () {
    test('既定はお気に入りでない', () {
      expect(buildBook().isFavorite, isFalse);
      expect(buildBook().toMap()['is_favorite'], 0);
    });

    test('toMap / fromMap でお気に入りが往復する', () {
      final book = buildBook().copyWith(isFavorite: true);
      expect(book.toMap()['is_favorite'], 1);
      expect(Book.fromMap(book.toMap()).isFavorite, isTrue);
    });

    test('is_favorite カラムが無い場合はお気に入りでない', () {
      final map = buildBook().toMap()..remove('is_favorite');
      expect(Book.fromMap(map).isFavorite, isFalse);
    });

    test('copyWith で切り替え・維持できる', () {
      final book = buildBook().copyWith(isFavorite: true);
      expect(book.copyWith(isFavorite: false).isFavorite, isFalse);
      expect(book.copyWith(title: '別タイトル').isFavorite, isTrue);
    });
  });

  group('Book のページ数', () {
    Book pagesBook({
      ReadingStatus status = ReadingStatus.reading,
      int? totalPages,
      int? currentPage,
    }) {
      return Book(
        id: 'id-1',
        title: 'タイトル',
        author: '著者',
        status: status,
        createdAt: createdAt,
        totalPages: totalPages,
        currentPage: currentPage,
      );
    }

    test('toMap / fromMap で総ページ数・読んだページが往復する', () {
      final book = Book.fromMap(
        pagesBook(totalPages: 320, currentPage: 120).toMap(),
      );

      expect(book.totalPages, 320);
      expect(book.currentPage, 120);
    });

    test('列が無い（null）古いデータは未入力になる', () {
      final map = buildBook().toMap()
        ..remove('total_pages')
        ..remove('current_page');

      final book = Book.fromMap(map);

      expect(book.totalPages, isNull);
      expect(book.currentPage, isNull);
    });

    test('copyWith でページ数を変更・維持・クリアできる', () {
      final book = pagesBook(totalPages: 320, currentPage: 120);

      expect(book.copyWith(currentPage: 200).currentPage, 200);
      expect(book.copyWith(title: '別').totalPages, 320);
      expect(book.copyWith(totalPages: null).totalPages, isNull);
      expect(book.copyWith(currentPage: null).currentPage, isNull);
    });

    test('進み具合は読んだページ ÷ 総ページ数（％は切り捨て）', () {
      final book = pagesBook(totalPages: 320, currentPage: 120);

      expect(book.readingProgress, 120 / 320);
      expect(book.readingProgressPercent, 37);
    });

    test('読んだページが未入力なら 0%、総ページ数を超えたら 100%', () {
      expect(pagesBook(totalPages: 320).readingProgressPercent, 0);
      expect(
        pagesBook(totalPages: 320, currentPage: 999).readingProgressPercent,
        100,
      );
    });

    test('読了の本は 100%、総ページ数が分からない本は null', () {
      expect(
        pagesBook(
          status: ReadingStatus.completed,
          totalPages: 320,
          currentPage: 10,
        ).readingProgress,
        1,
      );
      expect(pagesBook(currentPage: 120).readingProgress, isNull);
      expect(pagesBook(currentPage: 120).readingProgressPercent, isNull);
    });
  });

  group('Book の等しさ', () {
    test('全ての項目が同じなら等しく、ハッシュ値も同じ', () {
      final a = buildBook(rating: 4);
      final b = buildBook(rating: 4);

      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('ID が同じでも内容が違えば等しくない（更新を画面に反映するため）', () {
      final book = buildBook(rating: 4);

      expect(book.copyWith(title: '別のタイトル'), isNot(book));
      expect(book.copyWith(rating: 5), isNot(book));
      expect(book.copyWith(isFavorite: true), isNot(book));
      expect(book.copyWith(currentPage: 10), isNot(book));
    });
  });

  group('Book のひとことメモ（memo）', () {
    test('toMap・fromMap で残り、copyWith で変えたり空にしたりできる', () {
      final book = buildBook().copyWith(memo: '読みたい');
      expect(Book.fromMap(book.toMap()).memo, '読みたい');
      expect(book.copyWith(memo: '読んだ').memo, '読んだ');
      expect(book.copyWith(memo: null).memo, isNull);
      // 渡さなければそのまま
      expect(book.copyWith(title: '別の本').memo, '読みたい');
    });

    test('memo の無い古いデータは null', () {
      final map = buildBook().toMap()..remove('memo');
      expect(Book.fromMap(map).memo, isNull);
    });
  });

  group('出版社', () {
    test('toMap・fromMap で残り、copyWith で変えたり空にしたりできる', () {
      final book = buildBook().copyWith(publisher: '岩波書店');
      expect(Book.fromMap(book.toMap()).publisher, '岩波書店');
      expect(book.copyWith(title: '別の本').publisher, '岩波書店');
      expect(book.copyWith(publisher: null).publisher, isNull);
      expect(book.copyWith(publisher: '新潮社'), isNot(book));
    });

    test('列の無い古いデータは null', () {
      final map = buildBook().toMap()..remove('publisher');
      expect(Book.fromMap(map).publisher, isNull);
    });
  });

  group('シリーズ名・巻数', () {
    test('toMap・fromMap で残り、copyWith で変えたり空にしたりできる', () {
      final book = buildBook().copyWith(
        seriesTitle: 'ONE PIECE',
        volumeNumber: 1.5,
      );
      final restored = Book.fromMap(book.toMap());
      expect(restored.seriesTitle, 'ONE PIECE');
      expect(restored.volumeNumber, 1.5);
      expect(book.copyWith(seriesTitle: null).seriesTitle, isNull);
      expect(book.copyWith(volumeNumber: null).volumeNumber, isNull);
      expect(book.copyWith(title: '別').volumeNumber, 1.5);
      expect(book.copyWith(volumeNumber: 2.0), isNot(book));
    });

    test('DB の巻数が整数で返っても小数として読む', () {
      final map = buildBook().toMap()..['volume_number'] = 3;
      expect(Book.fromMap(map).volumeNumber, 3.0);
    });

    test('列の無い古いデータは null', () {
      final map = buildBook().toMap()
        ..remove('series_title')
        ..remove('volume_number');
      final book = Book.fromMap(map);
      expect(book.seriesTitle, isNull);
      expect(book.volumeNumber, isNull);
    });

    test('seriesKey は前後の空白と英字の大文字・小文字を区別しない', () {
      expect(buildBook().seriesKey, isNull);
      expect(buildBook().copyWith(seriesTitle: '  ').seriesKey, isNull);
      expect(
        buildBook().copyWith(seriesTitle: ' One Piece ').seriesKey,
        buildBook().copyWith(seriesTitle: 'ONE PIECE').seriesKey,
      );
    });
  });

  group('表紙の写真（coverImage）', () {
    final book = Book(
      id: 'b',
      title: 'こころ',
      author: '',
      status: ReadingStatus.tsundoku,
      createdAt: DateTime(2026),
      coverImage: 'c.jpg',
    );

    test('cover_image の列に入れ、読み込むと元に戻る', () {
      expect(book.toMap()['cover_image'], 'c.jpg');
      expect(Book.fromMap(book.toMap()), book);
    });

    test('copyWith で変え、null で外せる。省略すれば残る', () {
      expect(book.copyWith(coverImage: 'd.jpg').coverImage, 'd.jpg');
      expect(book.copyWith(coverImage: null).coverImage, isNull);
      expect(book.copyWith(title: 'x').coverImage, 'c.jpg');
      expect(book.copyWith(coverImage: 'd.jpg'), isNot(book));
    });
  });
}
