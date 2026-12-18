import 'package:book_manager/providers/shelf_settings_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container(Map<String, Object> saved) async {
  SharedPreferences.setMockInitialValues(saved);
  final preferences = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('最初は「大きく」で、シリーズをまとめる', () async {
    final container = await _container({});
    expect(container.read(shelfLayoutProvider), ShelfLayout.largeGrid);
    expect(container.read(groupSeriesProvider), isTrue);
  });

  test('変えた設定を保存し、次に開いたときに読み込む', () async {
    final container = await _container({});
    await container
        .read(shelfLayoutProvider.notifier)
        .setLayout(ShelfLayout.list);
    await container
        .read(groupSeriesProvider.notifier)
        .setEnabled(enabled: false);

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('shelf_layout'), 'list');
    expect(preferences.getBool('shelf_group_series'), isFalse);

    final reopened = await _container({
      'shelf_layout': 'smallGrid',
      'shelf_group_series': false,
    });
    expect(reopened.read(shelfLayoutProvider), ShelfLayout.smallGrid);
    expect(reopened.read(groupSeriesProvider), isFalse);
  });

  test('知らない値が保存されていたら「大きく」', () async {
    final container = await _container({'shelf_layout': 'unknown'});
    expect(container.read(shelfLayoutProvider), ShelfLayout.largeGrid);
  });
}
