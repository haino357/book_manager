import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/utils/reading_statistics.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// 全ての読了日（再読前の読書履歴を含む）
///
/// booksProvider を監視しているため、本の追加・更新・再読・削除で再計算される。
final completionDatesProvider = FutureProvider<List<DateTime>>((ref) async {
  final books = await ref.watch(booksProvider.future);
  final histories = await ref
      .read(readingHistoryRepositoryProvider)
      .getAllHistories();
  return collectCompletionDates(books: books, histories: histories);
});
