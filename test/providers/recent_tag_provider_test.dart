import 'package:book_manager/models/tag.dart';
import 'package:book_manager/providers/recent_tag_provider.dart';
import 'package:book_manager/providers/tag_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/repositories/tag_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeTagsNotifier extends TagsNotifier {
  _FakeTagsNotifier(this._ids);
  final List<int> _ids;

  @override
  Future<List<TagWithBookCount>> build() async => [
    for (final id in _ids)
      (
        tag: Tag(id: id, name: 'タグ$id', createdAt: DateTime(2026)),
        bookCount: 1,
      ),
  ];
}

Future<ProviderContainer> _container(
  SharedPreferences preferences, {
  List<int> tagIds = const [1, 2, 3, 4, 5, 6, 7],
}) async {
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      tagsProvider.overrideWith(() => _FakeTagsNotifier(tagIds)),
    ],
  );
  addTearDown(container.dispose);
  await container.read(tagsProvider.future);
  return container;
}

void main() {
  late SharedPreferences preferences;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
  });

  test('使ったタグを先頭に入れ、同じタグは重ねず、5個で切れる', () async {
    final container = await _container(preferences);
    final notifier = container.read(recentTagIdsProvider.notifier);

    for (final id in [1, 2, 3, 4, 5, 6]) {
      await notifier.record(id);
    }
    expect(container.read(recentTagIdsProvider), [6, 5, 4, 3, 2]);

    await notifier.record(4);
    expect(container.read(recentTagIdsProvider), [4, 6, 5, 3, 2]);
    expect(preferences.getStringList('recent_filter_tag_ids'), [
      '4',
      '6',
      '5',
      '3',
      '2',
    ]);
  });

  test('保存した ID を読み込み、削除したタグは捨てる', () async {
    await preferences.setStringList('recent_filter_tag_ids', [
      '3',
      '99',
      'x',
      '1',
    ]);
    final container = await _container(preferences, tagIds: [1, 2, 3]);

    expect(container.read(recentTagIdsProvider), [3, 99, 1]);
    expect(
      [for (final e in container.read(recentTagsProvider)) e.tag.id],
      [3, 1],
    );

    // 保存し直すときにも削除したタグの ID を捨てる
    await container.read(recentTagIdsProvider.notifier).record(2);
    expect(container.read(recentTagIdsProvider), [2, 3, 1]);
  });
}
