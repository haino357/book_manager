/// メモに付けた画像
///
/// 画像のファイルはアプリのフォルダ（memo_images/）に置き、DB にはファイル名だけを持つ
/// （iOS ではアプリを更新するとフォルダの絶対パスが変わるため）。
class MemoImage {
  const MemoImage({
    required this.id,
    required this.memoId,
    required this.fileName,
    required this.sortOrder,
    required this.createdAt,
  });

  /// Map から画像を作成
  factory MemoImage.fromMap(Map<String, dynamic> map) {
    return MemoImage(
      id: map['id'] as int,
      memoId: map['memo_id'] as int,
      fileName: map['path'] as String,
      sortOrder: map['sort_order'] as int,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    );
  }

  final int id;
  final int memoId;

  /// memo_images/ の中のファイル名
  final String fileName;

  /// メモの中での並び順（0 から）
  final int sortOrder;
  final DateTime createdAt;

  /// データベース用の Map に変換
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'memo_id': memoId,
      'path': fileName,
      'sort_order': sortOrder,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is MemoImage &&
        other.id == id &&
        other.memoId == memoId &&
        other.fileName == fileName &&
        other.sortOrder == sortOrder &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(id, memoId, fileName, sortOrder, createdAt);
}
