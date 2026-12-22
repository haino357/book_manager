import 'package:book_manager/widgets/status_bar_tap_guard.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// iOS が「先頭へ戻る」の合図を送ったことにする
Future<void> _sendStatusBarTap(WidgetTester tester) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.statusBar.name,
    SystemChannels.statusBar.codec.encodeMethodCall(
      const MethodCall('handleScrollToTop'),
    ),
    (_) {},
  );
  await tester.pumpAndSettle();
}

void main() {
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);
  late ScrollController controller;

  Future<void> pump(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(800, 1000)
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(top: 24)
      ..viewPadding = const FakeViewPadding(top: 24);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => StatusBarTapGuard(child: child!),
        home: Builder(
          builder: (context) {
            controller = PrimaryScrollController.of(context);
            return Scaffold(
              appBar: AppBar(title: const Text('一覧')),
              body: ListView(
                primary: true,
                children: [
                  for (var i = 0; i < 50; i++)
                    ListTile(
                      title: Text('項目$i'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              Scaffold(appBar: AppBar(title: const Text('次'))),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
    controller.jumpTo(500);
    await tester.pumpAndSettle();
    // 前の操作の影響が残らないようにする
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('ステータスバーを押すと、これまでどおり先頭へ戻る', variant: ios, (tester) async {
    await pump(tester);

    await tester.tapAt(const Offset(400, 10));
    await _sendStatusBarTap(tester);

    expect(controller.offset, 0);
  });

  testWidgets('押したことがアプリに届かず、合図だけが来ても先頭へ戻る', variant: ios, (tester) async {
    await pump(tester);

    await _sendStatusBarTap(tester);

    expect(controller.offset, 0);
  });

  testWidgets('AppBar の高さを押しても先頭へ戻らず、少したてばまた効く', variant: ios, (tester) async {
    await pump(tester);

    await tester.tapAt(const Offset(400, 50));
    await _sendStatusBarTap(tester);
    expect(controller.offset, 500);

    await tester.pump(const Duration(milliseconds: 500));
    await _sendStatusBarTap(tester);
    expect(controller.offset, 0);
  });

  testWidgets('戻るボタンで戻っても、スクロール位置を保つ', variant: ios, (tester) async {
    await pump(tester);
    await tester.tap(find.text('項目12'));
    await tester.pumpAndSettle();
    expect(find.text('次'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    // 合図は、戻る動きが始まって前の画面が手前に出てから届く
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await _sendStatusBarTap(tester);

    expect(find.text('一覧'), findsOneWidget);
    expect(controller.offset, 500);
  });
}
