/// 本を分類するタグ（例: 技術書・小説・ビジネス）
///
/// 本とタグは多対多（1冊に複数のタグ、1つのタグに複数の本）。
class Tag {
  const Tag({required this.id, required this.name, required this.createdAt});

  factory Tag.fromMap(Map<String, dynamic> map) {
    return Tag(
      id: map['id'] as int,
      name: map['name'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    );
  }

  final int id;
  final String name;
  final DateTime createdAt;

  /// タグ名の最大文字数
  static const maxNameLength = 20;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  Tag copyWith({String? name}) {
    return Tag(id: id, name: name ?? this.name, createdAt: createdAt);
  }

  /// 入力されたタグ名を整える（前後の空白を除き、連続する空白を1つにする）
  static String normalizeName(String name) {
    return name.trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Tag &&
            other.id == id &&
            other.name == name &&
            other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(id, name, createdAt);

  @override
  String toString() => 'Tag(id: $id, name: $name)';
}
