import 'package:flutter/rendering.dart';

/// 本棚の「大きく」のカードの並べ方
///
/// カードは縦横の比をそろえて並べる。列が増えた直後やとても狭い画面では、カードが細くなった分だけ
/// 低くなって題名などが入りきらないので、高さが [minMainAxisExtent] を下回らないようにする。
class ShelfCardGridDelegate extends SliverGridDelegateWithMaxCrossAxisExtent {
  const ShelfCardGridDelegate({
    required super.maxCrossAxisExtent,
    required super.childAspectRatio,
    required super.crossAxisSpacing,
    required super.mainAxisSpacing,
    required this.minMainAxisExtent,
  });

  final double minMainAxisExtent;

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final layout = super.getLayout(constraints);
    if (layout.getGeometryForChildIndex(0).mainAxisExtent >=
        minMainAxisExtent) {
      return layout;
    }
    return SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: maxCrossAxisExtent,
      crossAxisSpacing: crossAxisSpacing,
      mainAxisSpacing: mainAxisSpacing,
      mainAxisExtent: minMainAxisExtent,
    ).getLayout(constraints);
  }

  @override
  bool shouldRelayout(ShelfCardGridDelegate oldDelegate) =>
      oldDelegate.minMainAxisExtent != minMainAxisExtent ||
      super.shouldRelayout(oldDelegate);
}
