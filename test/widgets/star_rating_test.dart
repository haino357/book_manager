import 'package:book_manager/widgets/star_rating.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child) {
  return MaterialApp(home: Scaffold(body: child));
}

void main() {
  testWidgets('評価の数だけ塗りつぶした星を表示する', (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(const StarRating(rating: 3)));

    expect(find.byIcon(Icons.star), findsNWidgets(3));
    expect(find.byIcon(Icons.star_border), findsNWidgets(2));
    expect(find.byType(IconButton), findsNothing);
  });

  testWidgets('未評価なら全て空の星を表示する', (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(const StarRating(rating: null)));

    expect(find.byIcon(Icons.star), findsNothing);
    expect(find.byIcon(Icons.star_border), findsNWidgets(5));
  });

  testWidgets('星をタップすると評価が通知される', (WidgetTester tester) async {
    int? changed = -1;
    await tester.pumpWidget(
      _wrap(StarRating(rating: null, onChanged: (value) => changed = value)),
    );

    await tester.tap(find.byKey(const ValueKey('star_rating_4')));
    expect(changed, 4);
  });

  testWidgets('現在と同じ星をタップすると評価がクリアされる', (WidgetTester tester) async {
    int? changed = -1;
    await tester.pumpWidget(
      _wrap(StarRating(rating: 2, onChanged: (value) => changed = value)),
    );

    await tester.tap(find.byKey(const ValueKey('star_rating_2')));
    expect(changed, isNull);
  });
}
