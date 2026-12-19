import 'package:book_manager/services/home_widget_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ウィジェットのタップの URI から本の ID を取り出す', () {
    expect(
      bookIdFromWidgetUri(Uri.parse('tsundoku://book/abc-123')),
      'abc-123',
    );
    expect(bookIdFromWidgetUri(Uri.parse('tsundoku://book/')), isNull);
    expect(bookIdFromWidgetUri(Uri.parse('tsundoku://other/abc')), isNull);
    expect(bookIdFromWidgetUri(Uri.parse('https://book/abc')), isNull);
    expect(bookIdFromWidgetUri(Uri.parse('tsundoku://book/a/b')), isNull);
  });
}
