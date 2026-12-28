/// アプリ内で表示する文字列
///
/// 画面に表示する文言はここに集約し、各画面からは定数・関数として参照する。
/// 値を埋め込む文言は関数にしている。
/// 開発者向けのログ（AppLogger）や assert のメッセージは対象外。
class AppStrings {
  AppStrings._();

  // ---------------------------------------------------------------------------
  // アプリ情報
  // ---------------------------------------------------------------------------
  /// アプリ名（ホーム画面・アプリ内のタイトル）
  static const appTitle = 'Tsundoku';

  /// ストア・紹介ページなどで使う正式名称
  static const appFullName = 'Tsundoku - 積読・読書記録';

  // ---------------------------------------------------------------------------
  // 共通
  // ---------------------------------------------------------------------------
  static const cancel = 'キャンセル';
  static const delete = '削除';
  static const edit = '編集';
  static const retry = '再試行';
  static const save = '保存';
  static const close = '閉じる';
  static const update = '更新';
  static const notSet = '未設定';
  static const unknown = '不明';
  static const currencySymbol = '¥';
  static const errorOccurred = 'エラーが発生しました';
  static String errorOccurredWithDetail(Object error) => 'エラーが発生しました: $error';
  static String errorWithDetail(Object error) => 'エラー: $error';

  // ---------------------------------------------------------------------------
  // ナビゲーション
  // ---------------------------------------------------------------------------
  static const navBookshelf = '本棚';
  static const navStatistics = '統計';
  static const navCalendar = 'カレンダー';
  static const navSettings = '設定';

  // ---------------------------------------------------------------------------
  // 読書ステータス
  // ---------------------------------------------------------------------------
  static const statusAll = '全て';
  static const statusWishlist = '未購入';
  static const statusTsundoku = '積読';
  static const statusReading = '読書中';
  static const statusCompleted = '読了';

  // ---------------------------------------------------------------------------
  // お気に入り
  // ---------------------------------------------------------------------------
  static const favorite = 'お気に入り';
  static const addToFavorites = 'お気に入りに追加';
  static const removeFromFavorites = 'お気に入りから外す';

  // ---------------------------------------------------------------------------
  // ホーム画面
  // ---------------------------------------------------------------------------
  static const searchHint = 'タイトル・著者名で検索';

  // 並び替え
  static const sortByCreatedAt = '登録日';
  static const sortByTitle = 'タイトル';
  static const sortByAuthor = '著者';
  static const sortByPublisher = '出版社';
  static const sortByRating = '評価';
  static const sortByCompletedAt = '読了日';
  static const sortByUpdatedAt = '更新日';
  static const sortNewestFirst = '新しい順';
  static const sortOldestFirst = '古い順';
  static const sortTextAscending = '昇順（A→Z・あ→ん）';
  static const sortTextDescending = '降順（Z→A・ん→あ）';
  static const sortHighestFirst = '高い順';
  static const sortLowestFirst = '低い順';
  static String sortTooltip(String field, String direction) =>
      '並び替え（$field・$direction）';
  static const emptyBookshelf = '本がまだありません';
  static const emptyBookshelfGuide = '下の＋ボタンから本を追加してください';
  static const noSearchResults = '該当する本が見つかりません';

  /// 例: 「積読: 3冊 / 合計 ¥2,860」
  static String statusPriceSummary(String status, int count, String total) =>
      '$status: $count冊 / 合計 $total';
  static String unpricedBooksNote(int count) => '金額の分からない$count冊は合計に含みません';
  static const priceSourceNote = '金額は購入情報の支払額（無ければ本の価格）で数えています';

  // 積読のまとめ（本棚・統計）
  static String tsundokuSummary(int count, String amount) =>
      '積読 $count冊・$amount';
  static String tsundokuUnpriced(int count) => '金額不明 $count冊';
  static const showTsundokuOnly = '積読の本だけを表示';
  static const tsundokuStatsTitle = '積読のまとめ';
  static const tsundokuCountLabel = '冊数';
  static const tsundokuAmountLabel = '合計金額';
  static const tsundokuLongest = 'いちばん長い積読';
  static String tsundokuLongestValue(String title, int days) =>
      '『$title』 $days日';
  static const tsundokuAverage = '平均の積読日数';
  static const tsundokuPeriods = '積んでいる期間';
  static const tsundokuUnderOneMonth = '1か月未満';
  static const tsundokuUnderSixMonths = '1か月〜半年';
  static const tsundokuUnderOneYear = '半年〜1年';
  static const tsundokuOneYearOrMore = '1年以上';
  static const tsundokuThisMonth = '今月';
  static String tsundokuAddedThisMonth(int count) => '積んだ本 $count冊';
  static String tsundokuStartedThisMonth(int count) => '読み始めた本 $count冊';
  static const tsundokuNone = '積読の本はありません';
  static const tsundokuSinceNote = '期間は購入日（購入情報が無ければ登録日）から数えています';
  static const tsundokuStatsLoadError = '積読のまとめを読み込めませんでした';

  // ---------------------------------------------------------------------------
  // 本の詳細
  // ---------------------------------------------------------------------------
  static const bookDetail = '本の詳細';
  static const bookNotFound = '本が見つかりません';
  static const rating = '評価';
  static const readingStatus = '読書ステータス';
  static const markAsPurchased = '購入した';

  // 次に読む・今日の1冊
  static const nextToRead = '次に読む';
  static const addToNextToRead = '次に読むに追加';
  static String removeFromNextToRead(int order) => '次に読むから外す（$order番目）';
  static const removeFromNextToReadTooltip = '次に読むから外す';
  static const showAllNextToRead = 'すべて';
  static const nextToReadEmpty = '次に読む本はありません';
  static const nextToReadEmptyGuide = '積読・未購入の本の詳細画面で「次に読むに追加」を押すと、ここに並びます';
  static const nextToReadShelfGuide = '積読の本の詳細画面で「次に読むに追加」を押すと、ここに並びます';
  static const nextToReadReorderHint = '長押ししてから動かすと、順番を変えられます。先頭が次の1冊です';
  static String nextToReadPosition(int order) => '$order番目';
  static String nextToReadCoverSemantics(String title, int order) =>
      '次に読む $order番目「$title」';
  static const todayPick = '今日の1冊';
  static const todayPickReadThis = 'これを読む';
  static const todayPickAnother = '別の本';
  static const todayPickNoTsundoku = '積読の本がありません';
  static String startedReading(String title) => '「$title」を読み始めました';
  static const selectBookToShowDetail = '本を選ぶと、ここに詳細が出ます';
  static const movedToTsundoku = '積読に移しました';
  static const reRead = 'もう一度読む';
  static const detailInfo = '詳細情報';
  static const isbn = 'ISBN';
  static const price = '価格';
  static const registeredDate = '登録日';
  static const startedDate = '読書開始日';
  static const completedDate = '読了日';
  static String editItem(String label) => '$labelを編集';
  static const readingHistory = '読書履歴';
  static const readingHistoryLoadError = '読書履歴を読み込めませんでした';
  static String readingHistoryRow(int count, String start, String end) =>
      '$count回目: $start 〜 $end';
  static const deleteBookTitle = '本を削除';
  static String deleteBookConfirm(String title) =>
      '「$title」を削除しますか？\nこの操作は取り消せません。';
  static const bookDeleted = '本を削除しました';
  static String reReadConfirm(String title) =>
      '「$title」をもう一度読みますか？\n現在の読書記録は履歴に保存されます。';

  // ---------------------------------------------------------------------------
  // 本の登録・編集
  // ---------------------------------------------------------------------------
  static const addBook = '本を追加';
  static const editBook = '本を編集';
  static const titleLabel = 'タイトル *';
  static const titleHint = '本のタイトルを入力';
  static const titleRequired = 'タイトルを入力してください';
  static const authorLabel = '著者';
  static const authorHint = '著者名を入力';
  static const publisherLabel = '出版社';
  static const publisherHint = '例: 岩波書店';
  static const isbnHint = 'ISBN番号を入力';
  static const coverUrlLabel = '表紙画像URL';
  static const coverUrlHint = '画像のURLを入力';
  static const priceHint = '例: 1980';
  static const pricePrefix = '¥ ';
  static const priceTooLarge = '価格が大きすぎます';

  // ---------------------------------------------------------------------------
  // シリーズ（巻数違いの本）
  // ---------------------------------------------------------------------------
  static const seriesLabel = 'シリーズ';
  static const seriesTitleLabel = 'シリーズ名';
  static const seriesTitleHint = '例: ONE PIECE（同じ名前の本をまとめます）';
  static const volumeNumberLabel = '巻数';
  static const volumeNumberHint = '例: 3';
  static const volumeSuffix = '巻';
  static const volumeNumberInvalid = '巻数は0以上の数で入力してください';
  static String volumeLabel(String volume) => '$volume巻';
  static String seriesWithVolume(String title, String volume) =>
      '$title（$volume巻）';
  static String seriesBookCount(int count) => '$count冊';
  static String seriesReadUpTo(String volume) => '$volume巻まで読了';
  static String seriesCompletedCount(int completed, int total) =>
      '読了 $completed/$total冊';
  static String seriesSemantics(String title, int count) =>
      'シリーズ「$title」$count冊';
  static const showSeriesBooks = 'シリーズの本を見る';
  static const seriesEmpty = 'このシリーズの本はありません';

  // ---------------------------------------------------------------------------
  // 読書ページ数の進捗
  // ---------------------------------------------------------------------------
  static const totalPages = '総ページ数';
  static const totalPagesHint = '例: 320';
  static const currentPage = '読んだページ';
  static const currentPageHint = 'どこまで読んだか（例: 120）';
  static const pageSuffix = 'ページ';
  static String pageCount(int pages) => '$pagesページ';
  static const pageNumberInvalid = '1以上の数を入力してください';
  static const pageNumberTooLarge = '数が大きすぎます';
  static String currentPageExceedsTotal(int total) =>
      '総ページ数（$totalページ）以下で入力してください';
  static const readingProgress = '読書の進み具合';
  static String readingProgressPages(int current, int total, int percent) =>
      '$current / $totalページ（$percent%）';
  static String readingProgressPagesOnly(int current) => '$currentページまで読みました';
  static const readingProgressNoPages = 'まだ読んだページを記録していません';
  static const readingProgressNeedsTotal = '総ページ数を入れると、進み具合を％で表示できます';
  static const updateCurrentPage = 'ページを更新';
  static String readingProgressPercent(int percent) => '$percent%';
  static const coverPreview = '表紙プレビュー';
  static const coverPhotoLabel = '表紙の写真';
  static const coverPhotoHint =
      '表紙が見つからないときは、本を撮って表紙にできます（表紙の画像URLより優先して表示します）';
  static const takeCoverPhoto = '表紙を撮る';
  static const pickCoverPhoto = '写真から選ぶ';
  static const removeCoverPhoto = '表紙の写真を外す';
  static const cropCover = '表紙の大きさに合わせる';
  static const done = '完了';
  static const coverLoadError = '画像を読み込めません';
  static const bookAdded = '本を追加しました';
  static const bookUpdated = '本を更新しました';

  // ---------------------------------------------------------------------------
  // メモ
  // ---------------------------------------------------------------------------
  /// 例: 「メモ (3)」。0件なら「メモ」
  static String memosTitle(int count) => count > 0 ? 'メモ ($count)' : 'メモ';
  static const addMemo = 'メモを追加';
  static const editMemo = 'メモを編集';
  static const noMemos = 'メモはまだありません';
  static const memoLoadError = 'メモを読み込めませんでした';
  static const deleteMemo = 'メモを削除';
  static const deleteMemoConfirm = 'このメモを削除しますか？';
  static const memoDeleteError = 'メモの削除中にエラーが発生しました。もう一度お試しください。';
  static const memoUpdateError = 'メモの更新に失敗しました';
  static const memoSaveError = 'メモの保存に失敗しました。もう一度お試しください。';
  static const memoAdded = 'メモを追加しました';
  static const memoUpdated = 'メモを更新しました';
  static const memoTypeLabel = 'メモの種類';
  static const pageLabel = 'ページ番号';
  static const pageHint = 'ページ番号を入力（任意）';
  static const sectionLabel = '章・セクション名';
  static const sectionHint = '章やセクション名を入力（任意）';
  static const contentRequired = '内容を入力してください';
  static const memoCompleted = '完了済み';

  // メモの種類
  static const memoTypeNote = '読書メモ';
  static const memoTypeQuote = '引用';
  static const memoTypeSummary = '要約';
  static const memoTypeReview = '感想';
  static const memoTypeVocabulary = '語彙・用語';
  static const memoTypeAction = 'TODO';

  // メモの種類ごとの入力欄のラベル
  static const memoContentLabelNote = 'メモ *';
  static const memoContentLabelQuote = '引用文 *';
  static const memoContentLabelSummary = '要約 *';
  static const memoContentLabelReview = '感想 *';
  static const memoContentLabelVocabulary = '用語・意味 *';
  static const memoContentLabelAction = 'アクション内容 *';

  // メモの種類ごとの入力欄のヒント
  static const memoContentHintNote = '気になった箇所や気づきを入力';
  static const memoContentHintQuote = '心に残った本の文をそのまま入力';
  static const memoCommentLabel = 'コメント';
  static const memoCommentHint = '気になった理由や自分の考えを入力（任意）';
  static const addQuote = '引用を追加';

  // メモの写真
  static const memoImagesLabel = '写真';
  static String memoImagesCount(int count, int max) => '写真（$count / $max枚）';
  static const takePhoto = '写真を撮る';
  static const pickPhotos = '写真を選ぶ';
  static String memoImageLimit(int max) => '写真は$max枚まで付けられます';
  static const memoImageReorderHint = '長押しして動かすと並べ替えられます';
  static const removeMemoImage = '写真を外す';
  static const memoImagePickFailed = '写真を読み込めませんでした';
  static const contentOrImageRequired = '入力するか、写真を付けてください';
  static String memoImageOpen(int index) => '写真 $index を開く';
  static String memoImagePosition(int index, int count) => '$index / $count';

  /// 引用の出どころ（例: p.123・第3章）。ページも章も無ければ空
  static String quoteSource({int? page, String? section}) =>
      [if (page != null) 'p.$page', ?section].join('・');
  static const memoContentHintSummary = '内容の要約を入力';
  static const memoContentHintReview = '感想やおすすめポイントを入力';
  static const memoContentHintVocabulary = '用語とその意味を入力';
  static const memoContentHintAction = 'やってみたいことを入力';

  // ---------------------------------------------------------------------------
  // 購入情報
  // ---------------------------------------------------------------------------
  static const purchaseInfo = '購入情報';
  static const addPurchaseInfo = '購入情報を追加';
  static const editPurchaseInfo = '購入情報を編集';
  static const recordPurchaseInfo = '購入情報を記録';
  static const recordPurchaseInfoOnAdd = '購入情報も記録する';
  static const noPurchaseInfo = '購入情報はまだありません';
  static const purchaseInfoLoadError = '購入情報を読み込めませんでした';
  static const deletePurchaseInfo = '購入情報を削除';
  static const deletePurchaseInfoConfirm = 'この購入情報を削除しますか？';
  static const purchaseInfoDeleted = '購入情報を削除しました';
  static const purchaseInfoDeleteError = '購入情報の削除に失敗しました';
  static const purchaseInfoAdded = '購入情報を追加しました';
  static const purchaseInfoUpdated = '購入情報を更新しました';
  static const purchaseInfoSaveError = '購入情報の保存に失敗しました。もう一度お試しください。';
  static const bookFormat = '形態';
  static const platform = '購入先';
  static const customPlatformLabel = '購入先の名前';
  static const customPlatformHint = '例: フリマアプリ';
  static const subscription = '読み放題';
  static const purchasedDate = '購入日';
  static const paidPrice = '支払額';
  static const paidPriceHelper = '実際に支払った金額（本の価格とは別に記録します）';
  static const purchaseNote = '備考';
  static const purchaseNoteHint = '例: セールで購入、ポイント利用';
  static const clearDate = '日付をクリア';

  /// 例: 「電子書籍（Kindle）」
  static String purchaseTitle(String format, String? platform) =>
      platform != null ? '$format（$platform）' : format;

  // 形態
  static const formatPaper = '紙の本';
  static const formatEbook = '電子書籍';
  static const formatAudiobook = 'オーディオブック';

  // 購入先
  static const platformAmazon = 'Amazon';
  static const platformBookstore = '書店';
  static const platformSecondhand = '中古・古本';
  static const platformLibrary = '図書館';
  static const platformGift = 'もらいもの';
  static const platformKindle = 'Kindle';
  static const platformKobo = '楽天Kobo';
  static const platformBookLive = 'BookLive!';
  static const platformHonto = 'honto';
  static const platformAppleBooks = 'Apple Books';
  static const platformGooglePlay = 'Google Play ブックス';
  static const platformDmmBooks = 'DMMブックス';
  static const platformComicSeemore = 'コミックシーモア';
  static const platformBookWalker = 'BOOK☆WALKER';
  static const platformAudible = 'Audible';
  static const platformAudiobookJp = 'audiobook.jp';
  static const platformOther = 'その他';

  // 読み放題サービス
  static const subscriptionNone = 'なし（購入）';
  static const subscriptionKindlePlus = 'Kindle+';
  static const subscriptionPrimeReading = 'Prime Reading';
  static const subscriptionKoboUnlimited = '楽天マガジン / Kobo読み放題';
  static const subscriptionBookLiveUnlimited = 'BookLive!読み放題';
  static const subscriptionDmmUnlimited = 'DMMブックス読み放題';
  static const subscriptionBookWalkerUnlimited = 'BOOK☆WALKER 読み放題';
  static const subscriptionLibrary = '電子図書館';
  static const subscriptionOther = 'その他の読み放題';

  // ---------------------------------------------------------------------------
  // 書籍検索
  // ---------------------------------------------------------------------------
  // 使い方（チュートリアル）
  static const tutorialSkip = 'スキップ';
  static const tutorialNext = '次へ';
  static const tutorialStart = 'はじめる';
  static String tutorialPageSemantics(int current, int total) =>
      '$total ページ中 $current ページ目';
  static const showTutorial = '使い方を見る';
  static const tutorialWelcomeTitle = 'Tsundoku へようこそ';
  static const tutorialWelcomeBody =
      '買った本、気になる本、読み終えた本。\n積読も読書の記録も、\nひとつの本棚で管理できます。';
  static const tutorialAddTitle = '本をかんたんに登録';
  static const tutorialAddBody =
      '本棚の右下の ＋ から登録します。\nタイトルや ISBN で検索するか、裏表紙のバーコードを読み取れば、書名・著者・表紙が自動で入ります。';
  static const tutorialStatusTitle = '4つのステータスで管理';
  static const tutorialStatusBody =
      '本の詳細画面でステータスを切り替えます。\n欲しい本は「未購入」で登録しておき、買ったら「購入した」で積読に移せます。';
  static const tutorialRecordTitle = '読んだ日を記録';
  static const tutorialRecordBody =
      '読んだページを進めたり読了にしたりすると、読書カレンダーにその日の記録が自動で付きます。\n連続読書日数も、カレンダーで確認できます。';
  static const tutorialOrganizeTitle = 'タグ・シリーズで整理';
  static const tutorialOrganizeBody =
      'タグで分類したり、巻数のある本をシリーズとしてまとめたりできます。\n統計の画面では、読んだ冊数や使った金額を振り返れます。';
  static const tutorialDataTitle = 'データはこの端末の中に';
  static const tutorialDataBody =
      '登録した本はこの端末にだけ保存され、サーバーには送られません。\n機種変更のときは、設定の「バックアップを書き出す」で引き継げます。';

  // バーコードの読み取り
  static const scanBarcode = 'バーコードを読み取る';
  static const scanBarcodeHint = '本の裏表紙の、978 または 979 から始まるバーコードを枠に写してください';
  static const scanNotIsbnHint =
      'ISBN ではないバーコードです。2段ある場合は、上の段（978・979 から始まる方）を写してください';
  static const toggleTorch = 'ライトを切り替える';
  static const cameraPermissionDenied =
      'カメラの使用が許可されていません。\n設定アプリで Tsundoku のカメラをオンにしてください';
  static const cameraUnavailable = 'カメラを使えませんでした';
  static const openSettingsApp = '設定を開く';
  static const searchBooks = '書籍を検索';
  static const searchBooksHint = 'ISBN・タイトル・著者名で検索';
  static const searchBooksGuide = 'ISBN・タイトル・著者名を入力して検索';
  static const searchNoResults = '検索結果がありません';
  static String searchError(Object error) => '検索エラー: $error';
  static const searchUnexpectedError = '検索エラー: 予期しないエラーが発生しました';
  static const searchNetworkError = '通信に失敗しました。ネットワークの接続を確認してください';
  static const searchRateLimited = '検索の回数が上限に達しました。しばらくしてから再度お試しください';
  static const searchServiceUnavailable = '書籍検索サービスを利用できませんでした';
  static const searchFailed = '書籍の検索に失敗しました';

  // ---------------------------------------------------------------------------
  // 統計
  // ---------------------------------------------------------------------------
  // 読書目標
  static const readingGoal = '読書目標';
  static const readingGoalEmpty = '年間・月間の目標冊数を決めると、ここに進み具合が出ます';
  static const readingGoalSet = '目標を決める';
  static const readingGoalEdit = '目標を変える';
  static const readingGoalYearly = '年間の目標';
  static const readingGoalMonthly = '月間の目標';
  static const readingGoalYearlyHint = '例: 50';
  static const readingGoalMonthlyHint = '例: 4';
  static const readingGoalNote = '空か0にすると、目標なしになります';

  static String readingGoalYear(int year) => '$year年';
  static String readingGoalMonth(int month) => '$month月';
  static String readingGoalCount(int count, int goal) => '$count / $goal冊';
  static String readingGoalRemaining(int count) => 'あと$count冊';
  static String readingGoalPace(int count) => 'このペースなら年末に$count冊';
  static const readingGoalAchieved = '目標を達成しました';
  static const readingGoalCongratulations = 'おめでとうございます！';
  static String readingGoalReached(String period, int goal) =>
      '$periodの目標 $goal冊を達成';

  static const statisticsEmpty = '本を登録すると統計が表示されます';
  static const totalBooks = '登録冊数';
  static const statusBreakdown = 'ステータス別内訳';
  static String statusRatio(int percent) => '$percent%';
  static String averageReadingProgress(int percent) => '平均 $percent% まで読んだ';
  static String readingCoverSemantics(String title, int? percent) =>
      percent == null ? '『$title』' : '『$title』 $percent%まで読んだ';
  static const bookUnit = '冊';
  static String bookCount(int count) => '$count冊';
  static const completionTrend = '読了冊数の推移';
  static const monthly = '月別';
  static const yearly = '年別';
  static const completionLoadError = '読了データを読み込めませんでした';

  // 読書アクティビティ（1年分の緑のタイル）
  static const readingActivity = '読書アクティビティ';
  static String readingActivitySummary(int days, String? pages) =>
      pages == null ? 'この1年で$days日' : 'この1年で$days日・$pagesページ';
  static const readingActivityHint = 'タイルを押すと、その日に読んだページ数が出ます';
  static const readingActivityNone = '記録なし';
  static const readingActivityNoPages = '記録あり（ページ数なし）';
  static String readingActivityPages(String pages) => '$pagesページ';
  static String readingActivityUnder(int pages) => '$pagesページ未満';
  static String readingActivityFrom(int pages) => '$pagesページ〜';
  static String readingActivityDay(DateTime day) =>
      '${day.year}年${day.month}月${day.day}日（${weekdayLabels[day.weekday - 1]}）';
  static const readingActivityOpenCalendar = 'カレンダーで見る';

  // 積み上げた高さ
  static const stackedHeightTitle = '積み上げた高さ';
  static const stackedHeightCompleted = '読んだ本を積み上げると';
  static const stackedHeightTsundoku = '積読の山';
  static const stackedHeightThisYear = '今年読んだ分';
  static const stackedHeightEmpty = '総ページ数を入れると、積み上げた高さを表示します';
  static String stackedHeightBooks(int count, String pages) =>
      '$count冊・$pagesページ';
  static String stackedHeightMissingNote(int count) => 'ページ数が未入力の$count冊は含みません';
  static String landmarkTimes(String landmark, String times) =>
      '$landmarkの$times倍';
  static String landmarkNextGoal(String remaining, String landmark) =>
      'あと$remainingで$landmark';
  static String landmarkAllReached(String landmark) => '$landmarkを超えました';
  static String heightCentimeters(String value) => '${value}cm';
  static String heightMeters(String value) => '${value}m';
  static String heightKilometers(String value) => '${value}km';
  static const landmarkBunkobon = '文庫本1冊（約1.5cm）';
  static const landmarkPetBottle = 'ペットボトル（約20cm）';
  static const landmarkChild = '小学生（約1.2m）';
  static const landmarkAdult = '大人（約1.7m）';
  static const landmarkGiraffe = 'キリン（約5m）';
  static const landmarkHouse = '2階建ての家（約10m）';
  static const landmarkGreatBuddha = '奈良の大仏（約15m）';
  static const landmarkTokyoTower = '東京タワー（333m）';
  static const landmarkSkytree = '東京スカイツリー（634m）';
  static const landmarkMountFuji = '富士山（3,776m）';
  static String monthLabel(int month) => '$month月';
  static String yearLabel(int year) => '$year年';
  static String recentMonthsSummary(int months, int total) =>
      '直近$monthsか月で$total冊';
  static String yearRangeSummary(int fromYear, int toYear, int total) =>
      '$fromYear〜$toYear年で$total冊';

  // ---------------------------------------------------------------------------
  // 読書カレンダー
  // ---------------------------------------------------------------------------
  static const readingCalendar = '読書カレンダー';
  static const recordReading = '記録する';
  static const record = '記録';
  static const recordFailed = '記録に失敗しました';
  static String readingRecorded(DateTime day) =>
      '${day.month}/${day.day}の読書を記録しました';
  static String recordReadingTitle(DateTime day) =>
      '${day.month}/${day.day}の読書を記録';
  static String dayLogsTitle(DateTime day) => '${day.month}/${day.day}の記録';
  static String monthlyReadingDays(int month) => '$month月の読書';
  static String dayCount(int days) => '$days日';
  static const readingStreak = '連続読書';
  static const noLogsForDay = 'この日の記録はありません';
  static const logLoadError = '記録を読み込めませんでした';
  static const noBookSpecified = '本の指定なし';
  static const deletedBook = '削除された本';
  static const deleteLog = '記録を削除';
  static const autoLogged = '自動で記録';
  static const undo = '取り消す';
  static String autoReadingLogged(List<DateTime> days) => days.length == 1
      ? '${days.single.month}/${days.single.day}の読書をカレンダーに記録しました'
      : '読書をカレンダーに${days.length}日分記録しました';
  static const autoReadingLogSetting = '読書を自動でカレンダーに記録';
  static const autoReadingLogDescription = '読んだページを進めたときや、読書中・読了にしたときに記録します';
  static const deleteLogConfirm = 'この読書記録を削除しますか？';
  static const logDeleteError = '記録の削除に失敗しました';
  static const doNotSpecifyBook = '本を指定しない';
  static String bookPickerSection(String status, int count) =>
      '$status（$count冊）';
  static const bookPickerEmpty = '読書中・積読・読了の本がありません';
  static const alreadyRecorded = '記録済み';
  static String alreadyRecordedBook(String title) => '$title（記録済み）';
  static const readingAlreadyRecorded = 'この日はすでに記録しています';
  static const previousMonth = '前の月';
  static const nextMonth = '次の月';
  static String yearMonth(DateTime date) => '${date.year}年${date.month}月';

  /// 曜日（月曜始まり。DateTime.weekday の 1=月曜 〜 7=日曜 に対応）
  static const weekdayLabels = ['月', '火', '水', '木', '金', '土', '日'];

  /// カレンダーの日付の読み上げ用ラベル
  static String calendarDaySemantics(DateTime day, int logCount) =>
      '${day.month}月${day.day}日${logCount > 0 ? '、記録$logCount件' : ''}';

  // ---------------------------------------------------------------------------
  // 星評価
  // ---------------------------------------------------------------------------
  static String ratingSemantics(int rating, int max) => '評価 $rating / $max';
  static const unrated = '未評価';

  // ---------------------------------------------------------------------------
  // タグ
  // ---------------------------------------------------------------------------
  static const tags = 'タグ';
  static const tagManagement = 'タグの管理';
  static const tagManagementDescription = '本を分類するタグを作成・名前の変更・削除できます';
  static const addTag = 'タグを追加';
  static const newTag = '新しいタグ';
  static const tagName = 'タグ名';
  static const tagNameHint = '例: 技術書・小説・ビジネス';
  static const tagNameRequired = 'タグ名を入力してください';
  static String tagNameTooLong(int max) => 'タグ名は$max文字以内で入力してください';
  static const tagNameDuplicate = '同じ名前のタグがあります';
  static const renameTag = 'タグ名を変更';
  static const deleteTag = 'タグを削除';
  static String deleteTagConfirm(String name, int bookCount) => bookCount > 0
      ? '「$name」を削除しますか？\n$bookCount冊の本からこのタグが外れます。本は削除されません。'
      : '「$name」を削除しますか？';
  static String tagDeleted(String name) => '「$name」を削除しました';
  static String tagBookCount(int count) => '$count冊';
  static const noTags = 'タグはまだありません';
  static const noTagsGuide = '右下のボタンからタグを作成できます';
  static const noTagsOnBook = 'タグは付いていません';
  static const editTags = 'タグを編集';
  static const tagsUpdated = 'タグを更新しました';
  static const seriesTagsTitle = 'シリーズ全巻のタグ';
  static const seriesTagsGuide =
      'チェックを入れたタグは全巻に付け、外したタグは全巻から外します。触らなかったタグはそのままです';
  static String seriesTagPartial(int count, int total) => '$count/$total冊';
  static String seriesTagsUpdated(int count) => '$count冊のタグを更新しました';
  static const seriesTagsUpdateError = 'タグの更新に失敗しました。どの巻のタグも変わっていません';
  static const tagFilterSheetTitle = 'タグで絞り込む';
  static String tagFilterActiveTooltip(String name) => 'タグで絞り込む（「$name」で絞り込み中）';
  static const changeTagFilter = '絞り込むタグを変える';
  static const clearTagFilterTooltip = 'タグの絞り込みを解除';
  static const searchTags = 'タグを検索';
  static const recentTags = '最近使ったタグ';
  static const allTagsByName = 'すべてのタグ（名前順）';
  static const noMatchingTags = '一致するタグはありません';
  static const clearTagFilter = '解除';
  static String tagSheetItemSemantics(
    String name,
    int bookCount, {
    required bool selected,
  }) => 'タグ「$name」$bookCount冊${selected ? '、選択中' : ''}';

  // ---------------------------------------------------------------------------
  // バックアップ（端末移行）
  // ---------------------------------------------------------------------------
  static const dataSection = 'データ';
  static const exportBackup = 'バックアップを書き出す';
  static const exportBackupDescription =
      '機種変更のときに、新しい端末で読み込めるファイル（ZIP）を作ります。メモ・表紙の写真も入ります';
  static const restoreBackup = 'バックアップから復元';
  static const restoreBackupDescription =
      '書き出した ZIP ファイルを展開せずにそのまま選ぶと、今のデータと置き換えます';
  static const backupExportFailed = 'バックアップを書き出せませんでした';
  static const backupNotJson =
      'ファイルを読み込めませんでした。書き出したバックアップファイル（.zip または .json）を選んでください';
  static const backupNotBackup = 'このアプリのバックアップファイルではありません';
  static const backupNewerVersion =
      '新しいバージョンのアプリで書き出されたファイルです。アプリを更新してから復元してください';
  static const backupInvalidData = 'ファイルの中身が壊れているため復元できません';
  static const backupReadFailed = 'ファイルを読み込めませんでした';
  static const restoreConfirmTitle = 'バックアップから復元しますか？';
  static String restoreConfirmFileInfo(String exportedAt, String appVersion) =>
      '書き出した日時: $exportedAt（バージョン $appVersion）';
  static String restoreConfirmContents({
    required int books,
    required int memos,
    required int purchases,
    required int readingLogs,
    required int tags,
    int images = 0,
    int covers = 0,
    int schedules = 0,
  }) =>
      '本 $books冊・メモ $memos件・購入情報 $purchases件・読書記録 $readingLogs件・タグ $tags個'
      '${images > 0 ? '・メモの写真 $images枚' : ''}'
      '${covers > 0 ? '・表紙の写真 $covers枚' : ''}'
      '${schedules > 0 ? '・読書スケジュール $schedules件' : ''}';
  static String restoreConfirmWarning(int currentBooks) =>
      '今のデータ（本 $currentBooks冊とそのメモ・購入情報・読書記録・タグ）はすべて消え、'
      'このファイルの内容に置き換わります。元に戻せません。';
  static const restore = '復元する';
  static const restoring = '復元しています…';
  static String restoreCompleted(int books) => '復元しました（本 $books冊）';
  static const restoreFailed = '復元できませんでした。データは復元前のまま残っています';

  // ---------------------------------------------------------------------------
  // Markdown の書き出し（AI・メモアプリ用）
  // ---------------------------------------------------------------------------
  static const exportMarkdown = 'Markdown で書き出す';
  static const exportMarkdownDescription = '本とメモを、AI やメモアプリで読める形で書き出します';
  static const markdownFormatTitle = '書き出す形を選んでください';
  static const markdownSingleFile = '1つのファイルにまとめる';
  static const markdownSingleFileDescription = 'AI に渡して、本棚全体について質問するのに向いています';
  static const markdownPerBook = '1冊ずつのファイル（ZIP）';
  static const markdownPerBookDescription = 'Obsidian などのメモアプリに取り込むのに向いています';
  static const markdownPrivacyNote =
      '書き出したファイルにはメモも入ります。AI のサービスに渡すときは、渡してよい内容か確かめてください。';
  static const markdownExportFailed = 'Markdown を書き出せませんでした';
  static const markdownUsingCustomTemplate = '1冊分は自分のテンプレートで書き出します';

  // Markdown のテンプレート
  static const markdownTemplate = 'Markdown のテンプレート';
  static const markdownTemplateOn = '自分のテンプレートを使う';
  static const markdownTemplateOff = '標準の形で書き出す';
  static const markdownTemplateUse = '自分のテンプレートを使う';
  static const markdownTemplateUseDescription = 'オンにすると、1冊分をこのテンプレートで書き出します';
  static const markdownTemplateLabel = 'テンプレート（1冊分）';
  static const markdownTemplateHint = '例: # {{title}}';
  static const markdownTemplateInsertDefault = '標準のテンプレートを入れる';
  static const markdownTemplateInsertDefaultConfirm =
      '今のテンプレートを標準のテンプレートに置き換えますか？';
  static const markdownTemplateReplace = '置き換える';
  static const markdownTemplatePreview = 'プレビュー';
  static const markdownTemplatePreviewSample = '登録した本が無いため、見本の本で表示しています';
  static const markdownTemplateSaved = 'テンプレートを保存しました';
  static const markdownTemplateEmpty = 'テンプレートを入力してください';
  static const markdownTemplateDiscardTitle = '変更を破棄しますか？';
  static const markdownTemplateDiscardMessage = '保存していない変更は消えます';
  static const markdownTemplateDiscard = '破棄する';
  static const markdownTemplateFieldsTitle = '使える項目（押すと入力欄に入ります）';
  static const markdownTemplateListFieldsTitle =
      'くり返す項目（中の項目は {{#…}} と {{/…}} の間で使います）';
  static const markdownTemplateSyntaxHelp =
      '{{項目}} で値を入れます。{{#項目}}…{{/項目}} は、値があるときだけ書き、'
      '一覧（メモ・タグなど）ならくり返します。{{^項目}}…{{/項目}} は値が無いときだけ書きます。'
      '日付は 2026-12-18 の形です。';
  static String markdownTemplateUnknownFields(String names) =>
      '使えない項目があります（空になります）: $names';
  static String markdownTemplateUnclosedTag(int line) =>
      '$line行目: 「{{」を「}}」で閉じてください';
  static String markdownTemplateEmptyName(int line) =>
      '$line行目: {{ }} の中に項目名を書いてください';
  static String markdownTemplateUnclosedSection(int line, String name) =>
      '$line行目: {{#$name}} に対応する {{/$name}} がありません';
  static String markdownTemplateUnexpectedClose(int line, String name) =>
      '$line行目: {{/$name}} に対応する {{#$name}} がありません';

  // テンプレートの項目の説明
  static const templateFieldDescriptions = {
    'title': 'タイトル',
    'author': '著者',
    'publisher': '出版社',
    'isbn': 'ISBN',
    'status': 'ステータス（未購入・積読・読書中・読了）',
    'rating': '評価（1〜5の数）',
    'stars': '評価（★★★★☆）',
    'price': '定価（¥1,980）',
    'total_pages': '総ページ数',
    'current_page': '読んだページ（読書中のみ）',
    'progress': '進み具合の％（読書中で総ページ数があるときのみ）',
    'favorite': 'お気に入りか（{{#favorite}}…{{/favorite}} で使う）',
    'next_order': '「次に読む」の順番（1 が次の1冊。入っていなければ空）',
    'cover_url': '表紙画像のURL',
    'created_at': '登録日',
    'started_at': '読書開始日',
    'completed_at': '読了日',
    'reading_days': '読書カレンダーに記録した日数',
    'note': 'ひとことメモ',
    'tags': 'タグ',
    'tags.name': 'タグ名',
    'tags.tag': 'Obsidian のタグに使える形（空白などを _ にしたもの）',
    'memos': 'メモ',
    'memos.type': '種類（引用・要約・感想など）',
    'memos.content': '本文（引用のときは引用文）',
    'memos.comment': '引用に付けたコメント',
    'memos.quote': '引用か（{{#quote}}…{{/quote}}）',
    'memos.quote_block': '引用文の各行の頭に > を付けたもの（ページ・章も続ける）',
    'memos.images': '写真を表示する ![](images/…)（1冊1ファイルの ZIP のときだけ）',
    'memos.image_count': '付けた写真の枚数',
    'memos.page': 'ページ',
    'memos.section': '章',
    'memos.created_at': '書いた日',
    'memos.done': 'TODO が済んだか（{{#done}}…{{/done}}）',
    'purchases': '購入情報',
    'purchases.format': '形態（紙の本・電子書籍など）',
    'purchases.platform': '購入先',
    'purchases.subscription': '読み放題のサービス',
    'purchases.purchased_at': '購入日',
    'purchases.price': '支払額',
    'purchases.note': 'メモ',
    'histories': '過去の読書（「もう一度読む」の前）',
    'histories.started_at': '読書開始日',
    'histories.completed_at': '読了日',
  };

  // ---------------------------------------------------------------------------
  // 通知（毎日の読書通知・読みかけの本の通知・読書スケジュール）・今日読んだ
  // ---------------------------------------------------------------------------
  static const notificationSection = '通知';
  static const notificationTime = '通知する時刻';
  static String notificationNext(DateTime at) =>
      '次の通知: ${at.month}/${at.day}（${weekdayLabels[at.weekday - 1]}）'
      '${timeOfDay(at.hour, at.minute)}';
  static const notificationNoReadingBook = '読書中の本が無いため、今は通知しません';
  static const notificationNotAllowed = '端末の設定で通知が許可されていません';
  static const openDeviceSettings = '設定を開く';
  static const notificationSettingFailed = '通知を設定できませんでした';
  static const readingReminder = '毎日の読書通知';
  static const readingReminderDescription = '読書中の本があり、その日の記録がまだ無いときに知らせます';
  static const readingReminderWeekdays = '通知する曜日';
  static const readingReminderPaused = 'しばらく記録が無いため、通知を止めています。読書を記録すると、また通知します';
  static const readingReminderTitle = '読書の時間です';
  static String readingReminderBody(String title, int streakDays) => [
    '『$title』の続きを読みませんか？',
    if (streakDays > 1) '今日読むと連続$streakDays日目です',
  ].join(' ');
  static const stalledBookReminder = '読みかけの本の通知';
  static const stalledBookReminderDescription = '読書中のまま、しばらく更新していない本を知らせます';
  static const stalledBookReminderDays = '知らせるまでの日数';
  static const stalledBookReminderRepeat =
      '更新しないままなら、同じ間隔で3回まで知らせます。毎日の読書通知と同じ日になるときは、こちらだけを知らせます';
  static const stalledBookReminderFinished =
      '読書中の本は、もう3回ずつ知らせました。本を更新すると、また日数を数えます';
  static const stalledBookReminderTitle = '読みかけの本があります';
  static String stalledBookReminderBody(
    String title,
    int days,
    int otherCount,
  ) => [
    '『$title』が$days日止まっています。続きを読みませんか？',
    if (otherCount > 0) 'ほかにも$otherCount冊あります',
  ].join(' ');
  static const readingSchedule = '読書スケジュール';
  static const readingScheduleDescription = '決めた日時や曜日に、読む予定を知らせます';
  static const addReadingSchedule = 'スケジュールを追加';
  static const editReadingSchedule = 'スケジュールを編集';
  static const deleteReadingSchedule = 'スケジュールを削除';
  static String deleteReadingScheduleConfirm(String title) =>
      '「$title」を削除しますか？';
  static const noReadingSchedules = 'スケジュールがありません';
  static const noReadingSchedulesGuide = '「毎朝7時に30分」のように決めておくと、その時刻に知らせます';
  static const readingScheduleName = 'スケジュール名';
  static const readingScheduleNameHint = '例: 朝の読書タイム';
  static const readingScheduleDefaultName = '読書の時間';
  static const readingScheduleRepeat = 'くり返す';
  static const readingScheduleOnce = '1回だけ';
  static const readingScheduleDate = '日付';
  static const readingScheduleBook = '読む本';
  static const readingScheduleDuration = '読む時間（任意）';
  static const readingScheduleDurationHint = '例: 30';
  static const readingScheduleDurationInvalid = '1分以上で入力してください';
  static const minuteUnit = '分';
  static String minutes(int minutes) => '$minutes分';
  static const select = '選ぶ';
  static const readingSchedulePast = '日時が過ぎています。これからの日時を選んでください';
  static const readingScheduleOver = '終了';
  static const readingScheduleLimit =
      '予約できる通知の数を超えます。曜日を減らすか、使わないスケジュールをオフにしてください';
  static const readingScheduleSaveError = 'スケジュールを保存できませんでした';
  static const readingScheduleDeleteError = 'スケジュールを削除できませんでした';
  static String readingScheduleSwitch(String title) => '「$title」を知らせる';
  static String bookTitleQuoted(String title) => '『$title』';
  static String readingScheduleBody(String? bookTitle, int? minutes) =>
      switch ((bookTitle, minutes)) {
        (final title?, final minutes?) => '『$title』を$minutes分読みましょう',
        (final title?, null) => '『$title』を読みましょう',
        (null, final minutes?) => '$minutes分、本を読みましょう',
        (null, null) => '本を読みましょう',
      };

  /// くり返す曜日（1 = 月曜）。毎日・平日・週末はまとめて書く
  static String weekdaysLabel(Set<int> weekdays) =>
      switch ((weekdays.toList()..sort()).join()) {
        '1234567' => '毎日',
        '12345' => '平日',
        '67' => '週末',
        _ => [
          for (final (index, label) in weekdayLabels.indexed)
            if (weekdays.contains(index + 1)) label,
        ].join('・'),
      };
  static String dateWithWeekday(DateTime date) =>
      '${date.year}/${date.month}/${date.day}'
      '（${weekdayLabels[date.weekday - 1]}）';
  static String timeOfDay(int hour, int minute) =>
      '$hour:${minute.toString().padLeft(2, '0')}';
  static String streakDays(int days) => '連続$days日';
  static const noStreak = '今日から始めましょう';
  static const readToday = '今日読んだ';
  static const readTodayDone = '今日は記録済み';
  static String readTodayRecorded(String? title) =>
      title == null ? '今日の読書を記録しました' : '『$title』を今日の読書に記録しました';

  // ---------------------------------------------------------------------------
  // 設定
  // ---------------------------------------------------------------------------
  static const organizeBooks = '本の整理';
  static const display = '表示';
  static const theme = 'テーマ';
  static const themeSystem = 'システム';
  static const themeLight = 'ライト';
  static const themeDark = 'ダーク';
  static const shelfLayout = '本棚の表示';
  static const shelfLayoutLargeGrid = '大きく';
  static const shelfLayoutSmallGrid = '小さく';
  static const shelfLayoutList = 'リスト';
  static const groupSeries = 'シリーズをまとめて表示';
  static const groupSeriesDescription = '同じシリーズ名の本を1枚にまとめます';
  static const appInfo = 'アプリ情報';
  static const appName = 'アプリ名';
  static const version = 'バージョン';
  static const versionFetchFailed = '取得失敗';
  static String versionForDev(String version) => '$version（開発用）';
  static const license = 'ライセンス';
  static const support = 'サポート';
  static const privacyPolicy = 'プライバシーポリシー';
  static const termsOfService = '利用規約';
  static const appIntroPage = 'アプリ紹介ページ';
  static const contact = 'お問い合わせ';
  static String cannotOpen(String title) => '$titleを開けませんでした';
}
