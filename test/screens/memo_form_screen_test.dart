import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book_memo.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:book_manager/repositories/book_memo_repository.dart';
import 'package:book_manager/screens/memo_form_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 保存の呼び出しを記録するリポジトリ（DB に触れない）
class _FakeBookMemoRepository implements BookMemoRepository {
  final added = <Map<String, Object?>>[];
  final updated = <BookMemo>[];

  @override
  Future<BookMemo> addMemo({
    required String bookId,
    required MemoType type,
    required String content,
    int? page,
    String? section,
    bool? isCompleted,
    String? comment,
  }) async {
    added.add({
      'bookId': bookId,
      'type': type,
      'content': content,
      'page': page,
      'section': section,
      'isCompleted': isCompleted,
      'comment': comment,
    });
    return _memo(type: type, content: content);
  }

  @override
  Future<BookMemo> updateMemo(BookMemo memo) async {
    updated.add(memo);
    return memo;
  }

  @override
  Future<List<BookMemo>> getMemosByBookId(String bookId) async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

BookMemo _memo({
  MemoType type = MemoType.note,
  String content = '本文',
  int? page,
  String? section,
  bool? isCompleted,
  String? comment,
}) {
  return BookMemo(
    id: 7,
    bookId: 'book-1',
    type: type,
    content: content,
    page: page,
    section: section,
    isCompleted: isCompleted,
    comment: comment,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );
}

Future<_FakeBookMemoRepository> _pumpForm(
  WidgetTester tester, {
  BookMemo? memo,
  MemoType initialType = MemoType.note,
}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repository = _FakeBookMemoRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [bookMemoRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MemoFormScreen(
                    bookId: 'book-1',
                    memo: memo,
                    initialType: initialType,
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return repository;
}

Finder _chip(MemoType type) =>
    find.widgetWithText(ChoiceChip, '${type.icon} ${type.displayName}');

void main() {
  testWidgets('メモの種類を6つとも選べる（最初は読書メモ）', (tester) async {
    await _pumpForm(tester);

    expect(find.text(AppStrings.addMemo), findsOneWidget);
    for (final type in MemoType.values) {
      expect(_chip(type), findsOneWidget);
    }
    expect(find.byType(ChoiceChip), findsNWidgets(6));
    expect(tester.widget<ChoiceChip>(_chip(MemoType.note)).selected, isTrue);
  });

  testWidgets('種類によってページ番号・章・完了の欄を出し分ける', (tester) async {
    await _pumpForm(tester);

    // 読書メモ: ページ番号だけ
    expect(find.text(AppStrings.pageLabel), findsOneWidget);
    expect(find.text(AppStrings.sectionLabel), findsNothing);
    expect(find.text(AppStrings.memoCompleted), findsNothing);
    expect(find.text(AppStrings.memoCommentLabel), findsNothing);

    // 引用: 引用文・コメント・ページ番号・章
    await tester.tap(_chip(MemoType.quote));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.memoContentLabelQuote), findsOneWidget);
    expect(find.text(AppStrings.memoCommentLabel), findsOneWidget);
    expect(find.text(AppStrings.pageLabel), findsOneWidget);
    expect(find.text(AppStrings.sectionLabel), findsOneWidget);

    // 要約: ページ番号と章
    await tester.tap(_chip(MemoType.summary));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.pageLabel), findsOneWidget);
    expect(find.text(AppStrings.sectionLabel), findsOneWidget);
    expect(find.text(AppStrings.memoContentLabelSummary), findsOneWidget);
    expect(find.text(AppStrings.memoCommentLabel), findsNothing);

    // 感想: ページ番号も章も無し
    await tester.tap(_chip(MemoType.review));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.pageLabel), findsNothing);
    expect(find.text(AppStrings.sectionLabel), findsNothing);

    // アクション（TODO）: 完了のチェック
    await tester.tap(_chip(MemoType.action));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.pageLabel), findsOneWidget);
    expect(find.text(AppStrings.memoCompleted), findsOneWidget);
  });

  testWidgets('本文が空（空白だけを含む）なら保存しない', (tester) async {
    final repository = await _pumpForm(tester);

    await tester.enterText(
      find.widgetWithText(TextFormField, AppStrings.memoContentLabelNote),
      '   ',
    );
    await tester.tap(find.text(AppStrings.save));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.contentRequired), findsOneWidget);
    expect(repository.added, isEmpty);
    expect(find.byType(MemoFormScreen), findsOneWidget);
  });

  testWidgets('追加: 前後の空白を除き、その種類で使わない欄は保存しない', (tester) async {
    final repository = await _pumpForm(tester);

    await tester.tap(_chip(MemoType.summary));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, AppStrings.pageLabel),
      '42',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, AppStrings.sectionLabel),
      ' 第二章 ',
    );
    // 感想に切り替えると、入力済みのページ番号・章は保存しない
    await tester.tap(_chip(MemoType.review));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, AppStrings.memoContentLabelReview),
      '  よかった  ',
    );
    await tester.tap(find.text(AppStrings.save));
    await tester.pumpAndSettle();

    expect(repository.added, [
      {
        'bookId': 'book-1',
        'type': MemoType.review,
        'content': 'よかった',
        'page': null,
        'section': null,
        'isCompleted': null,
        'comment': null,
      },
    ]);
    expect(find.byType(MemoFormScreen), findsNothing);
    expect(find.text(AppStrings.memoAdded), findsOneWidget);
  });

  testWidgets('引用を追加: 引用を選んだ状態で開き、引用文とコメントを分けて保存する', (tester) async {
    final repository = await _pumpForm(tester, initialType: MemoType.quote);

    expect(tester.widget<ChoiceChip>(_chip(MemoType.quote)).selected, isTrue);
    await tester.enterText(
      find.widgetWithText(TextFormField, AppStrings.memoContentLabelQuote),
      ' 向上心のないものは馬鹿だ ',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, AppStrings.memoCommentLabel),
      ' 先生に返ってくる言葉 ',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, AppStrings.pageLabel),
      '123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, AppStrings.sectionLabel),
      '下 先生と遺書',
    );
    await tester.tap(find.text(AppStrings.save));
    await tester.pumpAndSettle();

    expect(repository.added, [
      {
        'bookId': 'book-1',
        'type': MemoType.quote,
        'content': '向上心のないものは馬鹿だ',
        'page': 123,
        'section': '下 先生と遺書',
        'isCompleted': null,
        'comment': '先生に返ってくる言葉',
      },
    ]);
  });

  testWidgets('引用から別の種類に変えると、コメントは保存しない', (tester) async {
    final repository = await _pumpForm(tester, initialType: MemoType.quote);

    await tester.enterText(
      find.widgetWithText(TextFormField, AppStrings.memoCommentLabel),
      '考え',
    );
    await tester.tap(_chip(MemoType.note));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, AppStrings.memoContentLabelNote),
      'メモ',
    );
    await tester.tap(find.text(AppStrings.save));
    await tester.pumpAndSettle();

    expect(repository.added.single['comment'], isNull);
    expect(repository.added.single['type'], MemoType.note);
  });

  testWidgets('引用の編集: コメントを入れて開き、空にすると null で更新する', (tester) async {
    final repository = await _pumpForm(
      tester,
      memo: _memo(type: MemoType.quote, content: '一文', comment: '前の考え'),
    );

    expect(find.text('前の考え'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, AppStrings.memoCommentLabel),
      '  ',
    );
    await tester.tap(find.text(AppStrings.update));
    await tester.pumpAndSettle();

    final saved = repository.updated.single;
    expect(saved.content, '一文');
    expect(saved.comment, isNull);
  });

  testWidgets('編集: 今の内容を入れて開き、変えた内容で更新する', (tester) async {
    final repository = await _pumpForm(
      tester,
      memo: _memo(
        type: MemoType.action,
        content: '友人に勧める',
        page: 120,
        isCompleted: false,
      ),
    );

    expect(find.text(AppStrings.editMemo), findsOneWidget);
    expect(tester.widget<ChoiceChip>(_chip(MemoType.action)).selected, isTrue);
    expect(find.text('友人に勧める'), findsOneWidget);
    expect(find.text('120'), findsOneWidget);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isFalse,
    );

    await tester.tap(find.text(AppStrings.memoCompleted));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.update));
    await tester.pumpAndSettle();

    final saved = repository.updated.single;
    expect(saved.id, 7);
    expect(saved.content, '友人に勧める');
    expect(saved.page, 120);
    expect(saved.isCompleted, isTrue);
    expect(find.text(AppStrings.memoUpdated), findsOneWidget);
  });
}
