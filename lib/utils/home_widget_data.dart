import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/reading_log.dart';

/// ホーム画面のウィジェットに渡す情報
///
/// ウィジェットはアプリが動いていないときにも描き直されるため、「今日読んだか」は
/// ウィジェット側で [lastReadDate] と今日の日付をくらべて決める。
class HomeWidgetData {
  const HomeWidgetData({
    this.bookId,
    this.title,
    this.author,
    this.progressText,
    this.progressPercent,
    this.coverUrl,
    this.coverImage,
    required this.streakDays,
    this.lastReadDate,
  });

  /// 出す本（読書中の本が無ければ null）
  final String? bookId;
  final String? title;
  final String? author;

  /// 進み具合の文言（例: 「120 / 320ページ（37%）」。記録が無ければ null）
  final String? progressText;

  /// 進み具合のバー（0〜100。総ページ数が無ければ null）
  final int? progressPercent;
  final String? coverUrl;

  /// 撮った・選んだ表紙の写真のファイル名（[coverUrl] より優先する）
  final String? coverImage;

  /// [lastReadDate] の時点の連続読書日数
  final int streakDays;

  /// 最後に読書を記録した日（今日以前。記録が無ければ null）
  final DateTime? lastReadDate;

  /// ウィジェットに保存する値（Android の SharedPreferences に入れる）
  ///
  /// 無い値は空文字・-1 にする（null は保存先から消す意味になるため）。
  Map<String, Object> toWidgetMap() => {
    HomeWidgetKeys.bookId: bookId ?? '',
    HomeWidgetKeys.title: title ?? '',
    HomeWidgetKeys.author: author ?? '',
    HomeWidgetKeys.progressText: progressText ?? '',
    HomeWidgetKeys.progressPercent: progressPercent ?? -1,
    HomeWidgetKeys.streakDays: streakDays,
    HomeWidgetKeys.lastReadDate: lastReadDate == null
        ? ''
        : formatWidgetDate(lastReadDate!),
  };

  @override
  bool operator ==(Object other) =>
      other is HomeWidgetData &&
      other.bookId == bookId &&
      other.title == title &&
      other.author == author &&
      other.progressText == progressText &&
      other.progressPercent == progressPercent &&
      other.coverUrl == coverUrl &&
      other.coverImage == coverImage &&
      other.streakDays == streakDays &&
      other.lastReadDate == lastReadDate;

  @override
  int get hashCode => Object.hash(
    bookId,
    title,
    author,
    progressText,
    progressPercent,
    coverUrl,
    coverImage,
    streakDays,
    lastReadDate,
  );
}

/// ウィジェットと受け渡す値のキー（Android 側の ReadingWidgetData.kt と合わせる）
abstract final class HomeWidgetKeys {
  static const bookId = 'book_id';
  static const title = 'book_title';
  static const author = 'book_author';
  static const progressText = 'book_progress_text';
  static const progressPercent = 'book_progress_percent';
  static const streakDays = 'streak_days';
  static const lastReadDate = 'last_read_date';
  static const cover = 'book_cover';
}

/// ウィジェットに出す読書中の本を選ぶ
///
/// 読み始めた日が新しい本を優先し、同じなら登録が新しい本にする（無ければ null）。
Book? pickWidgetBook(Iterable<Book> books) {
  final reading = books.where((b) => b.status == ReadingStatus.reading).toList()
    ..sort((a, b) {
      final started = (b.startedAt ?? DateTime(0)).compareTo(
        a.startedAt ?? DateTime(0),
      );
      return started != 0 ? started : b.createdAt.compareTo(a.createdAt);
    });
  return reading.isEmpty ? null : reading.first;
}

/// 読書を記録した日のうち、今日以前で一番新しい日（無ければ null）
DateTime? lastReadDateOf(Iterable<DateTime> dates, {required DateTime today}) {
  final limit = ReadingLog.normalizeDate(today);
  DateTime? latest;
  for (final date in dates.map(ReadingLog.normalizeDate)) {
    if (!date.isAfter(limit) && (latest == null || date.isAfter(latest))) {
      latest = date;
    }
  }
  return latest;
}

/// ウィジェットに出す情報を作る
HomeWidgetData buildHomeWidgetData({
  required Iterable<Book> books,
  required int streakDays,
  DateTime? lastReadDate,
}) {
  final book = pickWidgetBook(books);
  return HomeWidgetData(
    bookId: book?.id,
    title: book?.title,
    author: (book?.author.isEmpty ?? true) ? null : book!.author,
    progressText: book == null ? null : _progressText(book),
    progressPercent: book?.readingProgressPercent,
    coverUrl: (book?.coverUrl?.isEmpty ?? true) ? null : book!.coverUrl,
    coverImage: (book?.coverImage?.isEmpty ?? true) ? null : book!.coverImage,
    streakDays: streakDays,
    lastReadDate: lastReadDate,
  );
}

String? _progressText(Book book) {
  final current = book.currentPage;
  final total = book.totalPages;
  final percent = book.readingProgressPercent;
  // 本の詳細画面と同じく、総ページ数があればまだ読んでいなくても「0 / 320ページ（0%）」
  if (total != null && percent != null) {
    return AppStrings.readingProgressPages(current ?? 0, total, percent);
  }
  if (current != null) {
    return AppStrings.readingProgressPagesOnly(current);
  }
  return null;
}

/// ウィジェットと受け渡す日付の形（例: 2026-12-19）
String formatWidgetDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
