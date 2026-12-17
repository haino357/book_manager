/// copyWithでnullableフィールドをnullにクリアするためのsentinel値
const _sentinel = Object();

/// 読書記録モデル（ある日に読書したことの記録）
class ReadingLog {
  ReadingLog({
    required this.id,
    required DateTime date,
    this.bookId,
    required this.createdAt,
  }) : date = normalizeDate(date);

  /// Mapから読書記録を作成
  factory ReadingLog.fromMap(Map<String, dynamic> map) {
    return ReadingLog(
      id: map['id'] as int,
      date: DateTime.fromMillisecondsSinceEpoch(map['date'] as int),
      bookId: map['book_id'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    );
  }

  /// 日付の時刻部分を切り捨てて 00:00:00 に正規化する
  static DateTime normalizeDate(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  final int id;

  /// 読書した日（時刻は 00:00:00 に正規化済み）
  final DateTime date;

  /// 読んだ本のID（任意。本が削除された場合も null になる）
  final String? bookId;
  final DateTime createdAt;

  /// データベース用のMapに変換
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'date': date.millisecondsSinceEpoch,
      'book_id': bookId,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  /// コピーを作成（一部のフィールドを変更）
  ReadingLog copyWith({
    int? id,
    DateTime? date,
    Object? bookId = _sentinel,
    DateTime? createdAt,
  }) {
    return ReadingLog(
      id: id ?? this.id,
      date: date ?? this.date,
      bookId: bookId == _sentinel ? this.bookId : bookId as String?,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ReadingLog && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
