import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/utils/date_formatter.dart';
import 'package:book_manager/utils/reading_status_color.dart';
import 'package:book_manager/widgets/reading_progress.dart';
import 'package:book_manager/widgets/star_rating.dart';
import 'package:material_ui/material_ui.dart';

/// 本のカードウィジェット
class BookCard extends StatelessWidget {
  const BookCard({
    super.key,
    required this.book,
    this.onTap,
    this.onFavoriteToggle,
  });
  final Book book;
  final VoidCallback? onTap;

  /// お気に入りの切り替え（null ならハートボタンを表示しない）
  final VoidCallback? onFavoriteToggle;

  bool get _isWishlist => book.status == ReadingStatus.wishlist;

  /// 読書の進み具合を表示するか（読書中で総ページ数が分かる本のみ）
  bool get _showsProgress =>
      book.status == ReadingStatus.reading &&
      book.readingProgressPercent != null;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 表紙画像
            Expanded(
              flex: 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 未購入の本は表紙を薄くして、手元にある本と区別する
                  Opacity(
                    opacity: _isWishlist ? 0.45 : 1,
                    child: _buildCoverImage(context),
                  ),
                  if (_isWishlist)
                    const Positioned(left: 4, top: 4, child: _WishlistBadge()),
                  if (onFavoriteToggle != null)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: _FavoriteButton(
                        isFavorite: book.isFavorite,
                        onPressed: onFavoriteToggle!,
                      ),
                    ),
                  // 星評価（読了かつ評価済みの場合）
                  if (book.status == ReadingStatus.completed &&
                      book.rating != null)
                    Positioned(
                      left: 4,
                      bottom: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: StarRating(rating: book.rating, size: 14),
                      ),
                    ),
                  // 読書の進み具合（読書中で総ページ数が分かる本のみ）
                  if (_showsProgress)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: CoverProgressBar(book: book),
                    ),
                ],
              ),
            ),
            // 本の情報
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // タイトル
                    Text(
                      book.title,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    // 著者
                    if (book.author.isNotEmpty)
                      Text(
                        book.author,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const Spacer(),
                    // ステータスチップ + 日付（読書中で進み具合が分かれば％）
                    Row(
                      children: [
                        _StatusChip(status: book.status),
                        if (book.status == ReadingStatus.completed &&
                            book.completedAt != null) ...[
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              formatDate(book.completedAt!),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Colors.green[600],
                                    fontSize: 10,
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ] else if (_showsProgress) ...[
                          const SizedBox(width: 4),
                          Text(
                            AppStrings.readingProgressPercent(
                              book.readingProgressPercent!,
                            ),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Colors.blue[600],
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ] else if (book.status == ReadingStatus.reading &&
                            book.startedAt != null) ...[
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              formatDate(book.startedAt!),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Colors.blue[600],
                                    fontSize: 10,
                                  ),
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
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCoverImage(BuildContext context) {
    if (book.coverUrl != null && book.coverUrl!.isNotEmpty) {
      return Image.network(
        book.coverUrl!,
        fit: BoxFit.cover,
        width: double.infinity,
        errorBuilder: (context, error, stackTrace) =>
            _buildPlaceholder(context),
      );
    }
    return _buildPlaceholder(context);
  }

  Widget _buildPlaceholder(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colorScheme.surfaceContainerHighest,
      child: Center(
        child: Icon(Icons.menu_book, size: 48, color: colorScheme.outline),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final ReadingStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status.displayName,
        style: TextStyle(
          fontSize: 10,
          color: status.color,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// 未購入の本の表紙に重ねるバッジ
class _WishlistBadge extends StatelessWidget {
  const _WishlistBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.shopping_cart_outlined, size: 12, color: Colors.white),
          SizedBox(width: 2),
          Text(
            AppStrings.statusWishlist,
            style: TextStyle(fontSize: 10, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

/// 表紙の右上に重ねるお気に入りボタン
class _FavoriteButton extends StatelessWidget {
  const _FavoriteButton({required this.isFavorite, required this.onPressed});

  final bool isFavorite;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: isFavorite
          ? AppStrings.removeFromFavorites
          : AppStrings.addToFavorites,
      icon: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.4),
          shape: BoxShape.circle,
        ),
        child: Icon(
          isFavorite ? Icons.favorite : Icons.favorite_border,
          size: 18,
          color: isFavorite ? Colors.pinkAccent : Colors.white,
        ),
      ),
    );
  }
}
