/// アプリから開く外部ページのURL
///
/// ページのソースは `pages/`（GitHub Pagesで公開）。
class AppUrls {
  const AppUrls._();

  /// アプリ紹介ページ
  static final Uri website = Uri.parse(
    'https://haino357.github.io/book_manager/',
  );

  /// プライバシーポリシー
  static final Uri privacyPolicy = Uri.parse(
    'https://haino357.github.io/book_manager/privacy.html',
  );

  /// 利用規約
  static final Uri termsOfService = Uri.parse(
    'https://haino357.github.io/book_manager/terms.html',
  );

  /// お問い合わせ（GitHub Issues）
  static final Uri contact = Uri.parse(
    'https://github.com/haino357/book_manager/issues',
  );
}
