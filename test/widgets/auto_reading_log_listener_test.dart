import 'package:book_manager/models/reading_log.dart';
import 'package:book_manager/providers/auto_reading_log_provider.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/repositories/reading_log_repository.dart';
import 'package:book_manager/widgets/auto_reading_log_listener.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 消した記録を覚えるだけのリポジトリ（DB に触れない）
class _FakeReadingLogRepository extends ReadingLogRepository {
  final deleted = <int>[];

  @override
  Future<void> deleteLog(int id) async => deleted.add(id);

  @override
  Future<int> getStreakDays({DateTime? today}) async => 0;
}

ReadingLog _autoLog(int id, DateTime date) => ReadingLog(
  id: id,
  date: date,
  bookId: 'b1',
  createdAt: date,
  source: ReadingLogSource.auto,
);

void main() {
  late ProviderContainer container;
  late _FakeReadingLogRepository repository;

  Future<void> pump(WidgetTester tester) async {
    repository = _FakeReadingLogRepository();
    container = ProviderContainer(
      overrides: [readingLogRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          builder: (context, child) => AutoReadingLogListener(child: child!),
          home: const Scaffold(body: Text('本の詳細')),
        ),
      ),
    );
  }

  testWidgets('自動で記録したら日付と「取り消す」を出し、押すと記録を消す', (tester) async {
    await pump(tester);

    container.read(autoReadingLogEventProvider.notifier).state =
        AutoReadingLogEvent([_autoLog(7, DateTime(2026, 12, 18))]);
    await tester.pumpAndSettle();

    expect(find.text('12/18の読書をカレンダーに記録しました'), findsOneWidget);
    await tester.tap(find.text('取り消す'));
    await tester.pumpAndSettle();

    expect(repository.deleted, [7]);
  });

  testWidgets('2日分付けたときは日数を出す', (tester) async {
    await pump(tester);

    container
        .read(autoReadingLogEventProvider.notifier)
        .state = AutoReadingLogEvent([
      _autoLog(1, DateTime(2026, 12, 18)),
      _autoLog(2, DateTime(2026, 12, 10)),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('読書をカレンダーに2日分記録しました'), findsOneWidget);
  });
}
