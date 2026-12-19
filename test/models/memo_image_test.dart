import 'package:book_manager/models/book_memo.dart';
import 'package:book_manager/models/memo_image.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final image = MemoImage(
    id: 3,
    memoId: 7,
    fileName: 'a.jpg',
    sortOrder: 1,
    createdAt: DateTime(2026, 12, 20, 1, 2),
  );

  test('toMap と fromMap で元に戻り、ファイル名は path の列に入れる', () {
    final map = image.toMap();
    expect(map, {
      'id': 3,
      'memo_id': 7,
      'path': 'a.jpg',
      'sort_order': 1,
      'created_at': DateTime(2026, 12, 20, 1, 2).millisecondsSinceEpoch,
    });
    expect(MemoImage.fromMap(map), image);
  });

  test('メモの画像は copyWith で変えられ、メモの toMap には入れない', () {
    final memo = BookMemo(
      id: 7,
      bookId: 'b',
      type: MemoType.note,
      content: '',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    expect(memo.images, isEmpty);

    final withImage = memo.copyWith(images: [image]);
    expect(withImage.images, [image]);
    expect(withImage.copyWith(content: 'x').images, [image]);
    expect(withImage.toMap().containsKey('images'), isFalse);
    expect(BookMemo.fromMap(withImage.toMap()).images, isEmpty);
  });
}
