import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// ステータスバーより下を押したときに、一覧が先頭へ戻らないようにする
///
/// iOS では、画面の上端を押すと一覧が先頭へ戻る。iPad ではこれが AppBar の高さまで効くため、
/// 戻るボタンを押すと、戻った先のスクロール位置も先頭に戻ってしまう。
/// ステータスバーそのものを押したときは、これまでどおり先頭へ戻す。
///
/// MaterialApp の builder で全体を包む。
class StatusBarTapGuard extends StatefulWidget {
  const StatusBarTapGuard({super.key, required this.child});

  final Widget child;

  @override
  State<StatusBarTapGuard> createState() => _StatusBarTapGuardState();
}

class _StatusBarTapGuardState extends State<StatusBarTapGuard> {
  /// 指を離してから「先頭へ戻る」の合図が届くまでを待つ時間
  static const _releaseDelay = Duration(milliseconds: 500);

  bool _isBlocking = false;
  Timer? _releaseTimer;

  @override
  void dispose() {
    _releaseTimer?.cancel();
    super.dispose();
  }

  void _onPointerDown(PointerDownEvent event) {
    _releaseTimer?.cancel();
    _isBlocking = event.position.dy > MediaQuery.viewPaddingOf(context).top;
  }

  void _onPointerEnd(PointerEvent event) {
    _releaseTimer?.cancel();
    _releaseTimer = Timer(_releaseDelay, () => _isBlocking = false);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerUp: _onPointerEnd,
      onPointerCancel: _onPointerEnd,
      child: _OriginBlocker(isBlocking: () => _isBlocking, child: widget.child),
    );
  }
}

/// [isBlocking] の間、左上の角（0, 0）が子に当たらないようにする
///
/// Scaffold は「先頭へ戻る」の合図を受けると、自分が左上の角に当たるか（いちばん手前に
/// 出ているか）を調べてから一覧を動かす。それを当たらないことにして止める。
class _OriginBlocker extends SingleChildRenderObjectWidget {
  const _OriginBlocker({required this.isBlocking, required super.child});

  final ValueGetter<bool> isBlocking;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderOriginBlocker(isBlocking);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderOriginBlocker renderObject,
  ) {
    renderObject.isBlocking = isBlocking;
  }
}

class _RenderOriginBlocker extends RenderProxyBox {
  _RenderOriginBlocker(this.isBlocking);

  ValueGetter<bool> isBlocking;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (position == Offset.zero && isBlocking()) {
      return false;
    }
    return super.hitTest(result, position: position);
  }
}
