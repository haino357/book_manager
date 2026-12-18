import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/models/shelf_entry.dart';
import 'package:book_manager/utils/date_formatter.dart';
import 'package:book_manager/utils/reading_status_color.dart';
import 'package:book_manager/utils/series_guess.dart';
import 'package:book_manager/widgets/book_card.dart';
import 'package:book_manager/widgets/book_cover_image.dart';
import 'package:material_ui/material_ui.dart';

/// 本棚の「小さく」表示の本（表紙とタイトルだけ）
class CompactBookCard extends StatelessWidget {
  const CompactBookCard({super.key, required this.book, this.onTap});

  final Book book;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isWishlist = book.status == ReadingStatus.wishlist;
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 未購入の本は表紙を薄くして、手元にある本と区別する
                  Opacity(
                    opacity: isWishlist ? 0.45 : 1,
                    child: BookCoverImage(book: book, iconSize: 32),
                  ),
                  if (book.isFavorite)
                    const Positioned(right: 4, top: 4, child: _FavoriteMark()),
                ],
              ),
            ),
            // ステータスの色の帯
            Container(height: 3, color: book.status.color),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
              child: Text(
                book.title,
                style: theme.textTheme.labelMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 本棚の「リスト」表示の本（1行に1冊）
class BookListTile extends StatelessWidget {
  const BookListTile({
    super.key,
    required this.book,
    this.onTap,
    this.onFavoriteToggle,
    this.showVolume = false,
  });

  final Book book;
  final VoidCallback? onTap;

  /// お気に入りの切り替え（null ならハートボタンを表示しない）
  final VoidCallback? onFavoriteToggle;

  /// 巻数を先頭に出すか（シリーズの画面で使う）
  final bool showVolume;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final volume = book.volumeNumber;
    final secondaryStyle = theme.textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final progress = book.status == ReadingStatus.reading
        ? book.readingProgressPercent
        : null;
    final String? detail;
    if (book.status == ReadingStatus.completed && book.completedAt != null) {
      detail = formatDate(book.completedAt!);
    } else if (progress != null) {
      detail = AppStrings.readingProgressPercent(progress);
    } else {
      detail = null;
    }

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            SizedBox(
              width: 48,
              height: 68,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Opacity(
                  opacity: book.status == ReadingStatus.wishlist ? 0.45 : 1,
                  child: BookCoverImage(book: book, iconSize: 24),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    showVolume && volume != null
                        ? '${AppStrings.volumeLabel(formatVolumeNumber(volume))}  ${book.title}'
                        : book.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (book.author.isNotEmpty)
                    Text(
                      book.author,
                      style: secondaryStyle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      BookStatusChip(status: book.status),
                      if (detail != null) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            detail,
                            style: secondaryStyle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            if (onFavoriteToggle != null)
              IconButton(
                onPressed: onFavoriteToggle,
                tooltip: book.isFavorite
                    ? AppStrings.removeFromFavorites
                    : AppStrings.addToFavorites,
                icon: Icon(
                  book.isFavorite ? Icons.favorite : Icons.favorite_border,
                  color: book.isFavorite
                      ? colorScheme.error
                      : colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// シリーズの読み進み（「8巻まで読了」、巻数が無ければ「読了 3/12冊」。読了が無ければ null）
String? seriesProgressText(ShelfSeriesEntry series) {
  final readUpTo = series.readUpToVolume;
  if (readUpTo != null) {
    return AppStrings.seriesReadUpTo(formatVolumeNumber(readUpTo));
  }
  if (series.completedCount > 0) {
    return AppStrings.seriesCompletedCount(
      series.completedCount,
      series.books.length,
    );
  }
  return null;
}

/// 本が重なったように見せるシリーズの表紙（右下に冊数）
class SeriesCover extends StatelessWidget {
  const SeriesCover({
    super.key,
    required this.series,
    this.iconSize = 48,
    this.showCount = true,
  });

  final ShelfSeriesEntry series;
  final double iconSize;

  /// 右下に冊数を出すか（表紙が小さいところでは出さず、文字で出す）
  final bool showCount;

  /// 後ろの本をずらす幅
  static const _offset = 5.0;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    Widget layer(double inset, Color color) => Positioned(
      left: inset,
      top: _offset * 2 - inset,
      right: _offset * 2 - inset,
      bottom: inset,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
      ),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        // 奥の2冊（右上にずらして重ねる）
        layer(_offset * 2, colorScheme.surfaceContainerHighest),
        layer(_offset, colorScheme.surfaceContainerHigh),
        Positioned(
          left: 0,
          top: _offset * 2,
          right: _offset * 2,
          bottom: 0,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Stack(
              fit: StackFit.expand,
              children: [
                BookCoverImage(book: series.coverBook, iconSize: iconSize),
                if (showCount)
                  Positioned(
                    right: 4,
                    bottom: 4,
                    child: _CountBadge(count: series.books.length),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// シリーズの冊数（表紙に重ねるので、テーマに関係なく黒地に白）
class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.layers_outlined, size: 12, color: Colors.white),
          const SizedBox(width: 2),
          Text(
            AppStrings.seriesBookCount(count),
            style: const TextStyle(fontSize: 11, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

/// 本棚の「大きく」表示のシリーズ
class SeriesCard extends StatelessWidget {
  const SeriesCard({super.key, required this.series, this.onTap});

  final ShelfSeriesEntry series;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = seriesProgressText(series);
    final author = series.books.first.author;
    return Semantics(
      label: AppStrings.seriesSemantics(series.title, series.books.length),
      button: true,
      excludeSemantics: true,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 4, 0),
                  child: SeriesCover(series: series),
                ),
              ),
              Expanded(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        series.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      if (author.isNotEmpty)
                        Text(
                          author,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      const Spacer(),
                      _SeriesChip(progress: progress),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 「シリーズ」と読み進みを並べたチップ
class _SeriesChip extends StatelessWidget {
  const _SeriesChip({required this.progress, this.count});

  final String? progress;

  /// 冊数（null なら出さない）
  final int? count;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        [
          AppStrings.seriesLabel,
          if (count != null) AppStrings.seriesBookCount(count!),
          ?progress,
        ].join('・'),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: colorScheme.onSecondaryContainer,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// 本棚の「小さく」表示のシリーズ
class CompactSeriesCard extends StatelessWidget {
  const CompactSeriesCard({super.key, required this.series, this.onTap});

  final ShelfSeriesEntry series;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: AppStrings.seriesSemantics(series.title, series.books.length),
      button: true,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: SeriesCover(series: series, iconSize: 32)),
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 4, 2, 0),
              child: Text(
                series.title,
                style: theme.textTheme.labelMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 本棚の「リスト」表示のシリーズ
class SeriesListTile extends StatelessWidget {
  const SeriesListTile({super.key, required this.series, this.onTap});

  final ShelfSeriesEntry series;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final progress = seriesProgressText(series);
    final author = series.books.first.author;
    final secondaryStyle = theme.textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    return Semantics(
      label: AppStrings.seriesSemantics(series.title, series.books.length),
      button: true,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              SizedBox(
                width: 56,
                height: 76,
                child: SeriesCover(
                  series: series,
                  iconSize: 24,
                  showCount: false,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      series.title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (author.isNotEmpty)
                      Text(
                        author,
                        style: secondaryStyle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const SizedBox(height: 4),
                    _SeriesChip(progress: progress, count: series.books.length),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

/// お気に入りの印（表紙に重ねるので、テーマに関係なく黒地）
class _FavoriteMark extends StatelessWidget {
  const _FavoriteMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.4),
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.favorite, size: 12, color: Colors.pinkAccent),
    );
  }
}
