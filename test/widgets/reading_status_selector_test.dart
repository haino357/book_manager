import 'package:book_manager/models/book.dart';
import 'package:book_manager/widgets/reading_status_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(
  WidgetTester tester, {
  required double width,
  double textScale = 1,
  ReadingStatus selected = ReadingStatus.wishlist,
  ValueChanged<ReadingStatus>? onChanged,
}) {
  return tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: ReadingStatusSelector(
                selected: selected,
                onChanged: onChanged ?? (_) {},
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('狭くても文字を大きくしても、どのステータスも1行に収まる', (WidgetTester tester) async {
    for (final width in [288.0, 343.0, 399.0, 400.0, 608.0]) {
      for (final textScale in [1.0, 2.0]) {
        await _pump(tester, width: width, textScale: textScale);
        expect(tester.takeException(), isNull);
        final heights = {
          for (final status in ReadingStatus.values)
            tester.getSize(find.text(status.displayName)).height,
        };
        expect(heights, hasLength(1), reason: '幅 $width・文字 $textScale倍');
        // 折り返していなければ、文字を縮めずに入る（文字の大きさが普通のとき）
        if (textScale == 1) {
          final label = find.text(ReadingStatus.wishlist.displayName);
          expect(
            tester.getRect(label).width,
            closeTo(tester.getSize(label).width, 0.1),
            reason: '幅 $width',
          );
        }
      }
    }
  });

  testWidgets('選んだ印は、広いときだけ出す', (WidgetTester tester) async {
    await _pump(tester, width: 343);
    expect(find.byIcon(Icons.check), findsNothing);
    await _pump(tester, width: 500);
    expect(find.byIcon(Icons.check), findsOneWidget);
  });

  testWidgets('押したステータスを知らせる', (WidgetTester tester) async {
    ReadingStatus? changed;
    await _pump(tester, width: 343, onChanged: (status) => changed = status);
    await tester.tap(find.text(ReadingStatus.reading.displayName));
    expect(changed, ReadingStatus.reading);
  });
}
