import 'package:book_manager/models/book_memo.dart';
import 'package:flutter_test/flutter_test.dart';

BookMemo _memo({
  int id = 1,
  MemoType type = MemoType.note,
  int? page,
  String? section,
  bool? isCompleted,
  String? comment,
}) {
  return BookMemo(
    id: id,
    bookId: 'book-1',
    type: type,
    content: '本文',
    page: page,
    section: section,
    isCompleted: isCompleted,
    comment: comment,
    createdAt: DateTime(2026, 1, 2, 3, 4),
    updatedAt: DateTime(2026, 1, 5),
  );
}

void main() {
  group('MemoType', () {
    test('value と fromValue で行き来できる（DB に保存する数は変えない）', () {
      expect(MemoType.values.map((t) => t.value), [0, 1, 2, 3, 4, 5]);
      for (final type in MemoType.values) {
        expect(MemoTypeExtension.fromValue(type.value), type);
      }
    });

    test('知らない数は読書メモとして扱う', () {
      expect(MemoTypeExtension.fromValue(99), MemoType.note);
      expect(MemoTypeExtension.fromValue(-1), MemoType.note);
    });

    test('全ての種類に表示名とアイコンがある', () {
      expect(MemoType.values.map((t) => t.displayName), [
        '読書メモ',
        '引用',
        '要約',
        '感想',
        '語彙・用語',
        'TODO',
      ]);
      expect(MemoType.values.map((t) => t.icon), [
        '📝',
        '💬',
        '📖',
        '⭐',
        '📚',
        '☑',
      ]);
    });
  });

  group('BookMemo の変換', () {
    test('toMap と fromMap で元に戻る', () {
      final memo = _memo(
        type: MemoType.action,
        page: 12,
        section: '第一章',
        isCompleted: true,
      );
      final restored = BookMemo.fromMap(memo.toMap());

      expect(restored.id, 1);
      expect(restored.bookId, 'book-1');
      expect(restored.type, MemoType.action);
      expect(restored.content, '本文');
      expect(restored.page, 12);
      expect(restored.section, '第一章');
      expect(restored.isCompleted, isTrue);
      expect(restored.comment, isNull);
      expect(restored.createdAt, DateTime(2026, 1, 2, 3, 4));
      expect(restored.updatedAt, DateTime(2026, 1, 5));
    });

    test('引用のコメントも toMap と fromMap で元に戻る', () {
      final memo = _memo(type: MemoType.quote, comment: '自分の考え');
      expect(BookMemo.fromMap(memo.toMap()).comment, '自分の考え');
    });

    test('comment の列が無い行（古い DB・バックアップ）も読める', () {
      final map = _memo().toMap()..remove('comment');
      expect(BookMemo.fromMap(map).comment, isNull);
    });

    test('toMap は DB の列名と形にする', () {
      expect(_memo(type: MemoType.quote, page: 5, comment: '考え').toMap(), {
        'id': 1,
        'book_id': 'book-1',
        'type': 1,
        'content': '本文',
        'page': 5,
        'section': null,
        'is_completed': null,
        'comment': '考え',
        'created_at': DateTime(2026, 1, 2, 3, 4).millisecondsSinceEpoch,
        'updated_at': DateTime(2026, 1, 5).millisecondsSinceEpoch,
      });
    });

    test('isCompleted は 1 = true、0 = false、null = null', () {
      for (final (stored, expected) in [(1, true), (0, false), (null, null)]) {
        final map = _memo().toMap()..['is_completed'] = stored;
        expect(BookMemo.fromMap(map).isCompleted, expected);
      }
      expect(_memo(isCompleted: true).toMap()['is_completed'], 1);
      expect(_memo(isCompleted: false).toMap()['is_completed'], 0);
      expect(_memo().toMap()['is_completed'], isNull);
    });
  });

  group('copyWith', () {
    test('渡した項目だけを変える', () {
      final memo = _memo(page: 3, section: '序章');
      final copied = memo.copyWith(
        type: MemoType.summary,
        content: '新しい本文',
        updatedAt: DateTime(2026, 2),
      );

      expect(copied.type, MemoType.summary);
      expect(copied.content, '新しい本文');
      expect(copied.updatedAt, DateTime(2026, 2));
      // 渡していない項目はそのまま
      expect(copied.page, 3);
      expect(copied.section, '序章');
      expect(copied.createdAt, memo.createdAt);
    });

    test('コメントを変えられ、渡さなければそのまま', () {
      final memo = _memo(type: MemoType.quote, comment: '前の考え');
      expect(memo.copyWith(comment: '新しい考え').comment, '新しい考え');
      expect(memo.copyWith(content: '別の文').comment, '前の考え');
    });

    test('ページ・章・完了・コメントは null を渡すと空にできる', () {
      final memo = _memo(
        page: 3,
        section: '序章',
        isCompleted: true,
        comment: '考え',
      );
      final cleared = memo.copyWith(
        page: null,
        section: null,
        isCompleted: null,
        comment: null,
      );

      expect(cleared.page, isNull);
      expect(cleared.section, isNull);
      expect(cleared.isCompleted, isNull);
      expect(cleared.comment, isNull);
    });
  });

  test('等しさは ID で比べる', () {
    // 内容が違っても ID が同じなら等しい
    expect(_memo(), _memo(type: MemoType.review));
    expect(_memo().hashCode, _memo(page: 9).hashCode);
    expect(_memo(), isNot(_memo(id: 2)));
  });
}
