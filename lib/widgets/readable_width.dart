import 'dart:math' as math;

import 'package:book_manager/utils/breakpoints.dart';
import 'package:material_ui/material_ui.dart';

/// 広い画面で、中身が横に間延びしないようにする
///
/// 中身の幅が [Breakpoints.readableWidth] を超えないような左右の余白を [builder] に渡す。
/// 余白はスクロールする部品の padding に足して使う（余白の上でもスクロールできるように）。
class ReadableWidth extends StatelessWidget {
  const ReadableWidth({super.key, required this.builder});

  final Widget Function(BuildContext context, EdgeInsets margin) builder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final extra = constraints.maxWidth - Breakpoints.readableWidth;
        return builder(
          context,
          EdgeInsets.symmetric(horizontal: math.max(0, extra / 2)),
        );
      },
    );
  }
}
