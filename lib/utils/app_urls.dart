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

  /// サポート（よくある質問とお問い合わせの窓口）
  static final Uri support = Uri.parse(
    'https://haino357.github.io/book_manager/support.html',
  );
}
