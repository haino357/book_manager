final _separator = RegExp('[,，、/／]');

/// 著者の文字列から、筆頭著者（最初の1人）を取り出す（著者が無ければ空文字）
///
/// 書籍検索の「A, B」と、手入力の「A、B」「A/B」などを同じように分ける。
/// 「・」は「J・K・ローリング」のように名前の中で使うため、区切りとして扱わない。
String firstAuthor(String author) => author
    .split(_separator)
    .map((name) => name.trim())
    .firstWhere((name) => name.isNotEmpty, orElse: () => '');
