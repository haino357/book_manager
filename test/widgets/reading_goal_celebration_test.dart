import 'package:book_manager/providers/reading_goal_provider.dart';
import 'package:book_manager/providers/statistics_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/widgets/reading_goal_celebration.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 読了日（テストで変える）
final _datesProvider = StateProvider<List<DateTime>>((ref) => const []);

void main() {
  late ProviderContainer container;
  late DateTime now;
  final navigatorKey = GlobalKey<NavigatorState>();

  Future<void> pump(
    WidgetTester tester, {
    int? yearly,
    int? monthly,
    int initial = 0,
    bool accessible = false,
  }) async {
    SharedPreferences.setMockInitialValues({
      'reading_goal_yearly': ?yearly,
      'reading_goal_monthly': ?monthly,
    });
    final preferences = await SharedPreferences.getInstance();
    now = DateTime(2026, 12, 22);
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        statisticsClockProvider.overrideWithValue(() => now),
        completionDatesProvider.overrideWith(
          (ref) async => ref.watch(_datesProvider),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(_datesProvider.notifier).state = List.filled(initial, now);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          navigatorKey: navigatorKey,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(accessibleNavigation: accessible),
            child: ReadingGoalCelebration(child: child!),
          ),
          home: const Scaffold(body: Text('本棚')),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// 読み終えた冊数を [count] にする
  Future<void> completed(WidgetTester tester, int count) async {
    container.read(_datesProvider.notifier).state = List.filled(count, now);
    await tester.pumpAndSettle();
  }

  final congratulations = find.text('おめでとうございます！');

  testWidgets('目標に届いたらお祝いを出し、時間がたつと消える', (tester) async {
    await pump(tester, yearly: 2, initial: 1);
    expect(congratulations, findsNothing);

    await completed(tester, 2);
    expect(congratulations, findsOneWidget);
    expect(find.text('2026年の目標 2冊を達成'), findsOneWidget);

    await tester.pump(readingGoalCelebrationDuration);
    await tester.pumpAndSettle();
    expect(congratulations, findsNothing);
  });

  testWidgets('年間と月間に同時に届いたら、1つにまとめて出す', (tester) async {
    await pump(tester, yearly: 2, monthly: 2, initial: 1);
    await completed(tester, 2);

    expect(congratulations, findsOneWidget);
    expect(find.text('2026年の目標 2冊を達成'), findsOneWidget);
    expect(find.text('12月の目標 2冊を達成'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    expect(congratulations, findsNothing);
  });

  testWidgets('読了を取り消してもう一度読了にしても、2度は出さない', (tester) async {
    await pump(tester, yearly: 2, initial: 1);
    await completed(tester, 2);
    await tester.tap(find.text('閉じる'));
    await completed(tester, 1);
    await completed(tester, 2);
    expect(congratulations, findsNothing);
  });

  testWidgets('目標を上げて届いたとき、次の月に届いたときは、また出す', (tester) async {
    await pump(tester, monthly: 1);
    await completed(tester, 1);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();

    await container
        .read(readingGoalsProvider.notifier)
        .save(yearly: null, monthly: 2);
    await completed(tester, 2);
    expect(find.text('12月の目標 2冊を達成'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();

    now = DateTime(2027);
    await completed(tester, 2);
    expect(find.text('1月の目標 2冊を達成'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
  });

  testWidgets('開いたときにもう届いている・目標を下げて届いたときは出さない', (tester) async {
    await pump(tester, yearly: 3, initial: 3);
    expect(congratulations, findsNothing);

    await container
        .read(readingGoalsProvider.notifier)
        .save(yearly: 2, monthly: 1);
    await tester.pumpAndSettle();
    expect(congratulations, findsNothing);
  });

  testWidgets('出ている間に画面を閉じても残り、下の画面も操作できる', (tester) async {
    await pump(tester, yearly: 1);
    navigatorKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('戻る'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await completed(tester, 1);
    expect(congratulations, findsOneWidget);

    await tester.tap(find.text('戻る'));
    await tester.pumpAndSettle();
    expect(find.text('本棚'), findsOneWidget);
    expect(congratulations, findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
  });

  testWidgets('スクリーンリーダーなどを使っているときは、閉じるまで残す', (tester) async {
    await pump(tester, yearly: 1, accessible: true);
    await completed(tester, 1);
    await tester.pump(readingGoalCelebrationDuration * 2);
    expect(congratulations, findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    expect(congratulations, findsNothing);
  });
}
