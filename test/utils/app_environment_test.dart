import 'package:book_manager/utils/app_environment.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('--flavor の名前から環境を決める', () {
    expect(AppEnvironment.fromFlavor('prod'), AppEnvironment.prod);
    expect(AppEnvironment.fromFlavor('dev'), AppEnvironment.dev);
  });

  test('--flavor が分からないときは開発用とみなす', () {
    expect(AppEnvironment.fromFlavor(null), AppEnvironment.dev);
    expect(AppEnvironment.fromFlavor('unknown'), AppEnvironment.dev);
  });

  test('App Group は dev と prod で分かれている', () {
    expect(
      AppEnvironment.prod.iosAppGroupId,
      'group.io.github.haino357.tsundoku',
    );
    expect(
      AppEnvironment.dev.iosAppGroupId,
      'group.io.github.haino357.tsundoku.dev',
    );
  });
}
