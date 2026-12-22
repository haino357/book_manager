/// copyWithでnullableフィールドをnullにクリアするためのsentinel値
const _sentinel = Object();

/// 読書の予定（決めた日時、または決めた曜日の時刻に知らせる）
class ReadingSchedule {
  const ReadingSchedule({
    this.id = 0,
    this.bookId,
    required this.title,
    required this.hour,
    required this.minute,
    this.weekdays = const {},
    this.date,
    this.durationMinutes,
    this.isEnabled = true,
    required this.createdAt,
  });

  /// Mapから読書の予定を作成
  factory ReadingSchedule.fromMap(Map<String, dynamic> map) {
    final date = map['scheduled_date'] as int?;
    return ReadingSchedule(
      id: map['id'] as int,
      bookId: map['book_id'] as String?,
      title: map['title'] as String,
      hour: map['notify_hour'] as int,
      minute: map['notify_minute'] as int,
      weekdays: {
        ...?(map['weekdays'] as String?)
            ?.split(',')
            .map(int.tryParse)
            .nonNulls
            .where(everyDay.contains),
      },
      date: date == null ? null : DateTime.fromMillisecondsSinceEpoch(date),
      durationMinutes: map['duration_minutes'] as int?,
      isEnabled: map['is_enabled'] == 1,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    );
  }

  static const everyDay = {1, 2, 3, 4, 5, 6, 7};
  static const workdays = {1, 2, 3, 4, 5};
  static const weekend = {6, 7};

  /// DB の ID（まだ保存していなければ 0）
  final int id;

  /// 読む本（null なら本を指定しない。本を削除したときも null になる）
  final String? bookId;
  final String title;

  /// 知らせる時刻（端末の時刻）
  final int hour;
  final int minute;

  /// くり返す曜日（DateTime.weekday の 1=月曜 〜 7=日曜）。1回だけなら空
  final Set<int> weekdays;

  /// 1回だけのときの日付（時刻は 00:00:00）。くり返すなら null
  final DateTime? date;

  /// 読む予定の時間（分）
  final int? durationMinutes;
  final bool isEnabled;
  final DateTime createdAt;

  bool get isRepeating => weekdays.isNotEmpty;

  bool get isEveryDay => weekdays.length == everyDay.length;

  ReadingSchedule copyWith({
    int? id,
    Object? bookId = _sentinel,
    String? title,
    int? hour,
    int? minute,
    Set<int>? weekdays,
    Object? date = _sentinel,
    Object? durationMinutes = _sentinel,
    bool? isEnabled,
  }) {
    return ReadingSchedule(
      id: id ?? this.id,
      bookId: bookId == _sentinel ? this.bookId : bookId as String?,
      title: title ?? this.title,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      weekdays: weekdays ?? this.weekdays,
      date: date == _sentinel ? this.date : date as DateTime?,
      durationMinutes: durationMinutes == _sentinel
          ? this.durationMinutes
          : durationMinutes as int?,
      isEnabled: isEnabled ?? this.isEnabled,
      createdAt: createdAt,
    );
  }

  /// データベース用のMapに変換
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'book_id': bookId,
      'title': title,
      'notify_hour': hour,
      'notify_minute': minute,
      'weekdays': isRepeating ? (weekdays.toList()..sort()).join(',') : null,
      'scheduled_date': date?.millisecondsSinceEpoch,
      'duration_minutes': durationMinutes,
      'is_enabled': isEnabled ? 1 : 0,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }
}
