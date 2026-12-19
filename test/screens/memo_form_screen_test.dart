import 'dart:io';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book_memo.dart';
import 'package:book_manager/models/memo_image.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:book_manager/repositories/book_memo_repository.dart';
import 'package:book_manager/screens/memo_form_screen.dart';
import 'package:book_manager/services/memo_image_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 保存の呼び出しを記録するリポジトリ（DB に触れない）
class _FakeBookMemoRepository implements BookMemoRepository {
  final added = <Map<String, Object?>>[];
  final updated = <BookMemo>[];

  /// 写した一時ファイルのパス（写したファイル名は saved-1.jpg から順に付ける）
  final savedFrom = <String>[];

  /// setImages の呼び出し（メモの ID と、ファイル名の並び）
  final imagesSet = <(int, List<String>)>[];

  @override
  Future<String> saveImageFile(String sourcePath) async {
    savedFrom.add(sourcePath);
    return 'saved-${savedFrom.length}.jpg';
  }

  @override
  Future<void> setImages(int memoId, List<String> fileNames) async {
    imagesSet.add((memoId, fileNames));
  }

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
    return _memo(type: type, content: content, id: 99);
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

/// 写真を撮る・選ぶ代わりに、決めておいたパスを返す
class _FakePicker extends MemoImagePicker {
  _FakePicker() : super();

  String? photo;
  List<String> library = [];
  PlatformException? error;
  final libraryLimits = <int>[];

  @override
  Future<String?> takePhoto() async {
    if (error case final e?) {
      throw e;
    }
    return photo;
  }

  @override
  Future<List<String>> pickFromLibrary({required int limit}) async {
    libraryLimits.add(limit);
    return library;
  }
}

BookMemo _memo({
  int id = 7,
  MemoType type = MemoType.note,
  String content = '本文',
  int? page,
  String? section,
  bool? isCompleted,
  String? comment,
  List<MemoImage> images = const [],
}) {
  return BookMemo(
    id: id,
    bookId: 'book-1',
    type: type,
    content: content,
    page: page,
    section: section,
    isCompleted: isCompleted,
    comment: comment,
    images: images,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );
}

late Directory _imageDir;

Future<_FakeBookMemoRepository> _pumpForm(
  WidgetTester tester, {
  BookMemo? memo,
  MemoType initialType = MemoType.note,
  _FakePicker? picker,
}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repository = _FakeBookMemoRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bookMemoRepositoryProvider.overrideWithValue(repository),
        memoImageDirectoryProvider.overrideWith((ref) async => _imageDir),
        memoImagePickerProvider.overrideWithValue(picker ?? _FakePicker()),
      ],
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
  setUpAll(() async {
    _imageDir = await Directory.systemTemp.createTemp('memo_form_images');
  });
  tearDownAll(() async {
    await _imageDir.delete(recursive: true);
  });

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

    expect(find.text(AppStrings.contentOrImageRequired), findsOneWidget);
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

  group('写真', () {
    Finder thumbnails() => find.byTooltip(AppStrings.removeMemoImage);

    testWidgets('撮った・選んだ写真を付けると、本文が空でも保存できる', (tester) async {
      final picker = _FakePicker()
        ..photo = '/tmp/photo.jpg'
        ..library = ['/tmp/a.jpg', '/tmp/b.jpg'];
      final repository = await _pumpForm(tester, picker: picker);

      expect(
        find.text(AppStrings.memoImagesCount(0, BookMemo.maxImages)),
        findsOneWidget,
      );
      await tester.tap(find.text(AppStrings.takePhoto));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.pickPhotos));
      await tester.pumpAndSettle();

      expect(thumbnails(), findsNWidgets(3));
      expect(
        find.text(AppStrings.memoImagesCount(3, BookMemo.maxImages)),
        findsOneWidget,
      );
      // 写真ライブラリでは、残りの枚数まで選べる
      expect(picker.libraryLimits, [BookMemo.maxImages - 1]);

      await tester.tap(find.text(AppStrings.save));
      await tester.pumpAndSettle();

      expect(repository.added.single['content'], '');
      expect(repository.savedFrom, [
        '/tmp/photo.jpg',
        '/tmp/a.jpg',
        '/tmp/b.jpg',
      ]);
      expect(repository.imagesSet.single.$1, 99);
      expect(repository.imagesSet.single.$2, [
        'saved-1.jpg',
        'saved-2.jpg',
        'saved-3.jpg',
      ]);
      expect(find.byType(MemoFormScreen), findsNothing);
    });

    testWidgets('写真を付けずに追加したときは、画像を保存しない', (tester) async {
      final repository = await _pumpForm(tester);

      await tester.enterText(
        find.widgetWithText(TextFormField, AppStrings.memoContentLabelNote),
        'メモ',
      );
      await tester.tap(find.text(AppStrings.save));
      await tester.pumpAndSettle();

      expect(repository.added, hasLength(1));
      expect(repository.imagesSet, isEmpty);
    });

    testWidgets('同じ写真を2回選んでも、2枚とも出して保存する', (tester) async {
      final picker = _FakePicker()..library = ['/tmp/same.jpg'];
      final repository = await _pumpForm(tester, picker: picker);

      await tester.tap(find.text(AppStrings.pickPhotos));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.pickPhotos));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(thumbnails(), findsNWidgets(2));
      await tester.tap(find.text(AppStrings.save));
      await tester.pumpAndSettle();
      expect(repository.savedFrom, ['/tmp/same.jpg', '/tmp/same.jpg']);
    });

    testWidgets('4枚付けると、撮る・選ぶを押せなくなる', (tester) async {
      final picker = _FakePicker()
        ..library = ['/tmp/1.jpg', '/tmp/2.jpg', '/tmp/3.jpg', '/tmp/4.jpg'];
      await _pumpForm(tester, picker: picker);

      await tester.tap(find.text(AppStrings.pickPhotos));
      await tester.pumpAndSettle();

      expect(thumbnails(), findsNWidgets(4));
      expect(
        find.text(AppStrings.memoImageLimit(BookMemo.maxImages)),
        findsOneWidget,
      );
      for (final label in [AppStrings.takePhoto, AppStrings.pickPhotos]) {
        final button = tester.widget<OutlinedButton>(
          find.ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate((w) => w is OutlinedButton),
          ),
        );
        expect(button.onPressed, isNull, reason: label);
      }
    });

    testWidgets('編集: 付けている写真を出し、外したり並べ替えたりして更新する', (tester) async {
      MemoImage image(int id, String name) => MemoImage(
        id: id,
        memoId: 7,
        fileName: name,
        sortOrder: id,
        createdAt: DateTime(2026),
      );
      final repository = await _pumpForm(
        tester,
        memo: _memo(
          content: '図のメモ',
          images: [image(0, 'a.jpg'), image(1, 'b.jpg'), image(2, 'c.jpg')],
        ),
      );

      expect(thumbnails(), findsNWidgets(3));
      expect(find.text(AppStrings.memoImageReorderHint), findsOneWidget);

      // 1枚目を外す → b, c
      await tester.tap(thumbnails().first);
      await tester.pumpAndSettle();
      expect(thumbnails(), findsNWidgets(2));

      // c を先頭に動かす → c, b
      final list = tester.widget<ReorderableListView>(
        find.byType(ReorderableListView),
      );
      list.onReorderItem!(1, 0);
      await tester.pumpAndSettle();

      await tester.tap(find.text(AppStrings.update));
      await tester.pumpAndSettle();

      // 保存済みの写真は写し直さない
      expect(repository.savedFrom, isEmpty);
      expect(repository.imagesSet.single.$1, 7);
      expect(repository.imagesSet.single.$2, ['c.jpg', 'b.jpg']);
    });

    testWidgets('編集で写真を全部外すと、画像なしで更新する（本文が空なら保存しない）', (tester) async {
      final repository = await _pumpForm(
        tester,
        memo: _memo(
          content: '',
          images: [
            MemoImage(
              id: 0,
              memoId: 7,
              fileName: 'a.jpg',
              sortOrder: 0,
              createdAt: DateTime(2026),
            ),
          ],
        ),
      );

      await tester.tap(thumbnails());
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.update));
      await tester.pumpAndSettle();

      // 本文も写真も無ければ保存しない
      expect(find.text(AppStrings.contentOrImageRequired), findsOneWidget);
      expect(repository.updated, isEmpty);

      await tester.enterText(
        find.widgetWithText(TextFormField, AppStrings.memoContentLabelNote),
        '本文',
      );
      await tester.tap(find.text(AppStrings.update));
      await tester.pumpAndSettle();
      expect(repository.imagesSet.single.$1, 7);
      expect(repository.imagesSet.single.$2, isEmpty);
    });

    testWidgets('カメラが許可されていなければ、設定を変えるよう伝える', (tester) async {
      final picker = _FakePicker()
        ..error = PlatformException(code: 'camera_access_denied');
      await _pumpForm(tester, picker: picker);

      await tester.tap(find.text(AppStrings.takePhoto));
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.cameraPermissionDenied), findsOneWidget);
      expect(thumbnails(), findsNothing);
    });
  });
}
