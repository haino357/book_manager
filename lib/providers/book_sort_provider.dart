import 'package:book_manager/models/book_sort.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// 本棚の並び順（端末に保存し、次に開いたときも同じにする）
class BookSortNotifier extends Notifier<BookSort> {
  static const _fieldKey = 'book_sort_field';
  static const _ascendingKey = 'book_sort_ascending';

  @override
  BookSort build() {
    final preferences = ref.read(sharedPreferencesProvider);
    final field = BookSortField.values
        .where((f) => f.name == preferences.getString(_fieldKey))
        .firstOrNull;
    if (field == null) {
      return BookSort.defaultSort;
    }
    return BookSort(
      field: field,
      ascending: preferences.getBool(_ascendingKey) ?? field.defaultAscending,
    );
  }

  /// 並び替えの基準を変える（向きはその基準の最初の向きにする）
  Future<void> setField(BookSortField field) async {
    if (field == state.field) {
      return;
    }
    await _save(BookSort.of(field));
  }

  /// 向きを変える
  Future<void> setAscending(bool ascending) async {
    await _save(BookSort(field: state.field, ascending: ascending));
  }

  Future<void> _save(BookSort sort) async {
    state = sort;
    final preferences = ref.read(sharedPreferencesProvider);
    await preferences.setString(_fieldKey, sort.field.name);
    await preferences.setBool(_ascendingKey, sort.ascending);
  }
}

final bookSortProvider = NotifierProvider<BookSortNotifier, BookSort>(
  BookSortNotifier.new,
);
