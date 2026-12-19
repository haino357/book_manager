import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/home_widget_provider.dart';
import 'package:book_manager/providers/purchase_info_provider.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/repositories/reading_log_repository.dart';
import 'package:book_manager/widgets/home_widget_listener.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/home_widget_provider_test.dart' show FakeHomeWidgetService;

class _FakeBooksNotifier extends BooksNotifier {
  @override
  Future<List<Book>> build() async => [
    Book(
      id: 'b1',
      title: 'こころ',
      author: '夏目漱石',
      status: ReadingStatus.reading,
      createdAt: DateTime(2026),
    ),
  ];
}

class _FakeReadingLogRepository extends ReadingLogRepository {
  @override
  Future<List<DateTime>> getReadDates() async => [];

  @override
  Future<int> getStreakDays({DateTime? today}) async => 0;
}

void main() {
  late FakeHomeWidgetService service;

  Future<void> pump(WidgetTester tester, {bool supported = true}) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    service = FakeHomeWidgetService(supported: supported);
    addTearDown(service.close);
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeWidgetServiceProvider.overrideWithValue(service),
          booksProvider.overrideWith(_FakeBooksNotifier.new),
          readingLogRepositoryProvider.overrideWithValue(
            _FakeReadingLogRepository(),
          ),
          bookMemosProvider('b1').overrideWith((ref) async => []),
          readingHistoriesProvider('b1').overrideWith((ref) async => []),
          purchaseInfosProvider('b1').overrideWith((ref) async => []),
        ],
        child: MaterialApp(
          navigatorKey: navigatorKey,
          builder: (context, child) =>
              HomeWidgetListener(navigatorKey: navigatorKey, child: child!),
          home: const Scaffold(body: Text('本棚')),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('本を読み込んだらウィジェットを作り直す', (tester) async {
    await pump(tester);

    expect(service.saved.last['book_id'], 'b1');
    expect(service.updates, 1);
  });

  testWidgets('ウィジェットをタップしたら、その本の詳細画面を開く（何度押しても重ならない）', (tester) async {
    await pump(tester);

    service.launches.add('b1');
    await tester.pumpAndSettle();
    expect(find.text('本の詳細'), findsOneWidget);

    service.launches.add('b1');
    await tester.pumpAndSettle();
    expect(find.text('本の詳細'), findsOneWidget);
    Navigator.of(tester.element(find.text('本の詳細'))).pop();
    await tester.pumpAndSettle();
    expect(find.text('本棚'), findsOneWidget);
  });

  testWidgets('ウィジェットを使えない端末では何もしない', (tester) async {
    await pump(tester, supported: false);

    expect(service.saved, isEmpty);
  });
}
