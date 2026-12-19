import 'dart:async';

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

  final navigatorKey = GlobalKey<NavigatorState>();

  Future<void> pump(WidgetTester tester, {bool accessible = false}) async {
    repository = _FakeReadingLogRepository();
    container = ProviderContainer(
      overrides: [readingLogRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          navigatorKey: navigatorKey,
          navigatorObservers: [
            container.read(autoReadingLogBannerObserverProvider),
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(accessibleNavigation: accessible),
            child: AutoReadingLogListener(child: child!),
          ),
          home: const Scaffold(body: Text('本の詳細')),
        ),
      ),
    );
  }

  /// 自動で1日分記録したことにする
  void logged() {
    container.read(autoReadingLogEventProvider.notifier).state =
        AutoReadingLogEvent([_autoLog(7, DateTime(2026, 12, 18))]);
  }

  final banner = find.text('12/18の読書をカレンダーに記録しました');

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

  testWidgets('表示時間がたつと消え、記録は残る', (tester) async {
    await pump(tester);
    logged();
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    expect(banner, findsOneWidget, reason: '取り消す時間を残すため、すぐには消さない');
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(banner, findsNothing);
    expect(repository.deleted, isEmpty);
  });

  testWidgets('スクリーンリーダーなどを使っているときは、時間がたっても消さない', (tester) async {
    await pump(tester, accessible: true);
    logged();
    await tester.pumpAndSettle();

    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();

    expect(banner, findsOneWidget);
  });

  testWidgets('別の画面を開いたり戻ったりすると消える', (tester) async {
    await pump(tester);

    // 開く
    logged();
    await tester.pumpAndSettle();
    unawaited(
      navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('別の本')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(banner, findsNothing);

    // 戻る
    logged();
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(banner, findsNothing);
    expect(repository.deleted, isEmpty);
  });

  testWidgets('保存してすぐ前の画面に戻ったときは、出したばかりのバナーを消さない', (tester) async {
    await pump(tester);
    unawaited(
      navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('本の編集')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 保存（記録が付く）→ すぐ戻る
    logged();
    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();

    expect(banner, findsOneWidget);
  });

  testWidgets('ダイアログを開いても消さない', (tester) async {
    await pump(tester);
    logged();
    await tester.pumpAndSettle();

    unawaited(
      showDialog<void>(
        context: navigatorKey.currentContext!,
        builder: (_) => const AlertDialog(content: Text('ページを更新')),
      ),
    );
    await tester.pumpAndSettle();

    expect(banner, findsOneWidget);
  });

  testWidgets('続けて記録したら新しいバナーに置き換える', (tester) async {
    await pump(tester);
    logged();
    await tester.pumpAndSettle();

    container.read(autoReadingLogEventProvider.notifier).state =
        AutoReadingLogEvent([_autoLog(8, DateTime(2026, 12, 19))]);
    await tester.pumpAndSettle();

    expect(banner, findsNothing);
    expect(find.text('12/19の読書をカレンダーに記録しました'), findsOneWidget);
  });
}
