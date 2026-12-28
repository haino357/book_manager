# Tsundoku - 積読・読書記録

<img src="assets/icon/app_icon.png" alt="アプリアイコン" width="96">

本の登録から読書記録・メモ・統計まで、端末内だけで管理できる Flutter 製の読書記録アプリ（iOS / Android）。

ホーム画面の表示名は「Tsundoku」。アプリの ID は iOS・Android とも `io.github.haino357.tsundoku`（GitHub Pages のドメインを逆にした形。ほかの開発者と重ならないようにするため）。リポジトリ名・Dart のパッケージ名は `book_manager` のまま。開発用のアプリは「Tsundoku Dev」（ID の末尾が `.dev`）として、本番と同じ端末に別に入る（[開発用と本番](#開発用devと本番prod)）。

## 主な機能

| 機能 | 内容 |
|---|---|
| ホーム画面のウィジェット | ホーム画面（iOS・Android）に、連続読書日数と今日読んだか（2×2）、読書中の本の表紙・進み具合と連続読書日数（4×2）を表示する。タップでその本の詳細画面を開く。日付が変わるとアプリを開かなくても表示が切り替わる |
| 使い方 | 初めて起動したときに、登録のしかた・ステータス・読書の記録・整理・データの保存先を6ページで紹介する（スキップできる。設定の「使い方を見る」からいつでも見直せる） |
| かんたん登録 | タイトルや ISBN で検索すると、書名・著者・出版社・表紙画像・価格を自動で入力できる（Google Books API）。本の裏表紙の ISBN バーコードをカメラで読み取って検索することもできる。手入力でも登録できる。表紙が見つからない本は、表紙を撮る（写真ライブラリから選ぶ）と表紙の比率（2:3）に切り抜いて表紙にできる |
| 読書ステータス | 「未購入」「積読」「読書中」「読了」の4つで管理。「購入した」ボタンで未購入から積読へ移せる |
| 本棚 | ステータス・お気に入り・タグ・キーワードで絞り込み。登録日・タイトル・著者・出版社・評価・読了日・更新日で並び替えられ（著者は、共著の本では最初の著者だけを見る。出版社が同じ本は著者・タイトルの順。更新日は、本の情報・メモ・購入情報・タグ・読書記録を変えた日時。お気に入りの付け外しでは変わらない。最初は更新日の新しい順）、選んだ並び順は次に開いたときも残る。本棚の上に積読の冊数と合計金額を出し、タップで積読に絞り込める。ステータスで絞り込むと、その冊数と合計金額を表示する（金額は購入情報の支払額、無ければ本の価格）。表示は「大きく（2列）」「小さく（3列以上）」「リスト」から選べる（本棚右上のボタンか設定画面） |
| シリーズ | 本にシリーズ名と巻数を付けられる（書籍検索で登録するとタイトルから推測して入力）。同じシリーズ名の本が2冊以上あると本棚で1枚にまとめ、冊数と「3巻まで読了」を表示する。押すとシリーズの本を巻数順に一覧する（まとめるかどうかは設定で切り替えられる）。シリーズの画面から、全巻のタグをまとめて付け外しできる |
| 次に読む・今日の1冊 | 積読・未購入の本を詳細画面の「次に読むに追加」で並べておき、本棚の上に表紙を横に並べる（先頭が次の1冊。絞り込み・検索中は出さない）。「すべて」の一覧画面で長押しして動かすと並べ替えられる。読書中・読了にした本や削除した本は外れる。「今日の1冊」は積読の本から1冊をランダムに選び、「これを読む」で読書中にできる |
| お気に入り | 一覧・詳細画面のハートボタンで付け外しできる |
| タグ | 「技術書」「小説」などのタグを本に複数付けて分類できる。タグは登録・編集画面や詳細画面で付け外しし、設定画面の「タグの管理」で作成・名前の変更・削除できる。本棚では、検索欄の横のタグボタンからシートを開き、検索や「最近使ったタグ」から選んで絞り込める。絞り込み中だけ、使用中のタグを本棚の上に出す（✕ で解除） |
| 評価 | 読了した本を星 1〜5 で評価できる |
| 読書の進み具合 | 総ページ数と読んだページを記録し、読書中の本は詳細画面にバーと「120 / 320ページ（37%）」、本棚のカードに％を表示する。総ページ数は書籍検索で自動入力できる |
| 読書履歴・再読 | 読み始めた日・読み終えた日を記録。「もう一度読む」で再読の記録も残せる |
| 読書メモ | 読書メモ・引用・要約・感想・語彙・TODO の6種類。ページ数や章も一緒に残せる。引用は本の文（引用文）と自分のコメントを分けて書け、本の詳細画面の「引用を追加」からすぐ書き始められる。メモには写真を4枚まで付けられ（カメラで撮る・写真ライブラリから選ぶ。長押しで並べ替え）、一覧のサムネイルをタップすると全画面で拡大・縮小できる。写真があれば本文は空でもよい |
| 購入情報 | 形態（紙・電子・オーディオ）、購入先、読み放題サービス、購入日、支払額を記録。1冊に複数記録できる |
| 読書カレンダー | 読んだ日を記録し、月ごとの読書日数と連続読書日数を表示する。読んだ本は表紙を並べた一覧（読書中・積読・読了の順、検索付き）から選べる。同じ日に同じ本は1回だけ記録できる。読んだページを進めたときや読書中・読了にしたときは、その日の記録を自動で付ける（「取り消す」で消せる。カレンダーでは「自動で記録」と表示。設定でオフにできる） |
| 今日読んだ・連続読書日数 | 本棚の上に連続読書日数と今日読んだかを出す。「今日読んだ」を押すと、読書中のうち最後に更新した本を今日の記録に付ける（読書中の本が無ければ本を指定しない。「取り消す」で消せる）。読書中の本の詳細画面からも、その本を記録できる |
| 毎日の読書通知 | 設定画面の「通知」でオンにすると、決めた時刻と曜日に、読書中の本（最後に更新した本）の続きを読むよう知らせる（初めはオフ・21:00・毎日）。その日の記録がもうあるとき・読書中の本が無いときは知らせない。最後の記録（または設定を変えた日）から7日たつと止まり、次に記録するとまた知らせる。タップでその本の詳細画面を開く。端末の中だけで予約し、サーバーは使わない |
| 読みかけの本の通知 | 設定画面の「通知」でオンにすると、読書中のまま決めた日数（7日・14日・30日）更新していない本を、決めた時刻に知らせる（初めはオフ・14日・21:00）。更新しないままなら同じ間隔で3回まで知らせ、本を更新すると日数を数え直す。同じ日に重なった本は1件にまとめる。毎日の読書通知と同じ日になるときは、こちらだけを知らせる。タップでその本の詳細画面を開く |
| 読書スケジュール | 設定画面の「通知」から、読む予定を好きな数だけ登録し、決めた時刻に知らせる。くり返し（毎日・平日・週末・好きな曜日）か、日付を選んで1回だけ。名前のほか、読む本と読む時間（分）も付けられる。予定ごとにオン・オフでき、過ぎた1回だけの予定は「終了」と出す。タップで選んだ本の詳細画面を開く（本を選んでいなければアプリを開くだけ）。端末に予約できる通知の数に限りがあるため、オンにできるのは合わせて32件まで（毎日と1回だけは1件、曜日を選ぶと曜日の数だけ使う）。バックアップに含まれる |
| 統計 | 読書アクティビティ（直近1年の読書を、日ごとの緑のタイルで出す。その日に読んだページ数が多いほど、ライトでは濃く、ダークでは明るい緑になる（20・50・100ページで区切る）。ページ数の無い記録だけの日は、いちばん少ない段階の色にする。ページ数は、読んだページを更新したときや読了にしたときに、カレンダーの記録と一緒に残す（「読書を自動でカレンダーに記録」がオフのときは残さない）。タイルを押すと日付とページ数が出て、カレンダーのその日へ移れる）、読書目標（年間・月間の目標冊数を決めると、進み具合・残りの冊数と、今のペースで年末に何冊になるかを出す。読了日で数え、もう一度読んだ本は読み終えるたびに1冊と数える。目標に届くと一度だけお祝いを出す。目標は端末に保存し、バックアップには含まない）、登録冊数、ステータス別の内訳（円グラフと、冊数・割合。読書中は読んでいる本の表紙と進み具合・平均も出す）、積読のまとめ（冊数・合計金額・いちばん長い積読・平均の積読日数・積んでいる期間ごとの冊数・今月積んだ本と読み始めた本。期間は購入日、無ければ登録日から数える）、月別・年別の読了冊数（棒グラフ）、読んだ本・積読の本を積み上げた高さ（総ページ数から計算し、身近なものとくらべる） |
| ダークモード | 設定画面で「システム / ライト / ダーク」を切り替えられる（初期値はシステム設定に合わせる） |
| バックアップ（機種変更） | 設定画面の「データ」から、全てのデータとメモの写真・表紙の写真を1つのファイル（ZIP。中は `backup.json` と `memo_images/`・`cover_images/`）に書き出し、新しい端末で読み込んで復元できる。復元するときは、書き出した ZIP を展開せずにそのまま選ぶ（自動で展開されてフォルダになったときは、中の `backup.json` と写真のフォルダを選んで圧縮し直せば読み込める）。前の形の JSON のバックアップも復元できる。復元すると今のデータは置き換わる |
| Markdown の書き出し | 設定画面の「データ」から、本とメモを Markdown で書き出せる。全ての本を1つのファイルにまとめる形（AI に渡す用）と、1冊1ファイルを ZIP にまとめる形（Obsidian などのメモアプリ用。YAML フロントマター付き）を選べる。1冊分の書き方は、`{{title}}` や `{{#memos}}…{{/memos}}` を使ったテンプレートで自分で決められる（プレビュー付き）。引用は `>` の引用として書き出し、ページ・章とコメントを続ける。メモの写真は、1冊1ファイルの ZIP では `images/` に入れて `![](images/…)` で表示し、1つのファイルでは枚数だけを書く |

登録したデータは端末内（SQLite）にだけ保存し、サーバーには送りません。アカウント登録も不要です。ネットワークを使うのは、書籍検索と表紙画像の表示だけです（Android 版では、バーコードの読み取りに使う Google ML Kit が、動作の情報（端末・アプリの情報、エラーなど）を Google に送ることがあります。カメラの映像や読み取った内容は送りません）。カメラはバーコードの読み取りと、メモ・表紙の写真を撮るときだけ使います。撮った写真は端末の中だけに保存し、送信しません。

> **注意**: データは端末内だけにあるため、アプリを削除するとデータも消えます。機種変更や削除の前に、設定画面の「データ」からバックアップを書き出してください。

## 技術スタック

バージョンは `.fvmrc`・`pubspec.lock`・Android / iOS のビルド設定に合わせて記載しています（2026年12月時点）。更新したときはこの表も合わせて直してください。

### フレームワーク・言語

| 項目 | バージョン | 備考 |
|---|---|---|
| Flutter | 3.50.2（stable） | [FVM](https://fvm.app/) で管理。`.fvmrc` が正で、CI も同じバージョンを使う |
| Dart | 3.14.2 | Flutter 3.50.2 に同梱。`pubspec.yaml` の SDK 制約は `^3.13.0` |
| UI | material_ui 1.11.0 | Flutter 本体から切り出された Material ウィジェット（`package:material_ui/material_ui.dart`）。`flutter/material.dart` は使わない |

### 主なパッケージ

| 分類 | パッケージ | バージョン | 用途 |
|---|---|---|---|
| 状態管理 | hooks_riverpod | 2.6.1 | 画面と状態の受け渡し（AsyncNotifier・FutureProvider など） |
| 状態管理 | flutter_hooks | 0.21.3+1 | 画面内の状態（入力欄のコントローラーなど） |
| データベース | sqflite | 2.4.2 | 端末内の SQLite（DB スキーマは v21） |
| データベース | path | 1.9.1 | DB ファイルのパス組み立て |
| ID | uuid | 4.5.3 | 本の ID の採番 |
| 通信 | http | 1.6.0 | Google Books API での書籍検索 |
| カメラ | mobile_scanner | 7.5.1 | 本の ISBN バーコードの読み取り |
| 写真 | image_picker | 1.2.4 | メモに付ける写真・表紙の写真を撮る・選ぶ（メモは長い辺 1600px の JPEG に縮める。Flutter 公式） |
| 写真 | image_cropper | 14.0.0 | 表紙の写真を表紙の比率（2:3）に切り抜く（縦 1000px の JPEG にする） |
| ウィジェット | home_widget | 0.11.0 | ホーム画面のウィジェットへの情報の受け渡し・タップの受け取り（iOS は App Group、ウィジェット本体は SwiftUI / Android は Kotlin） |
| 通知 | flutter_local_notifications | 23.2.0 | 毎日の読書通知・読みかけの本の通知・読書スケジュールの予約（Android は `compileSdk` 37 と core library desugaring が要る） |
| 通知 | timezone | 0.11.2 | 通知の日時を渡す型（flutter_local_notifications が使う） |
| グラフ | fl_chart | 1.3.2 | 統計画面の円グラフ・棒グラフ |
| 外部リンク | url_launcher | 6.3.3 | 設定画面からプライバシーポリシーなどを開く |
| アプリ情報 | package_info_plus | 9.0.0 | 設定画面のバージョン表示 |
| 設定の保存 | shared_preferences | 2.5.6 | 設定を端末に保存（テーマ・本棚の表示と並び順・自動記録のオン・オフ・最近使ったタグ・Markdown のテンプレート・使い方を見たか・読書目標・毎日の読書通知と読みかけの本の通知の設定）。バックアップには入らない |
| バックアップ | share_plus | 12.0.2 | バックアップ・Markdown のファイルを共有シートで書き出す |
| バックアップ | file_selector | 1.1.0 | 復元するバックアップファイルを選ぶ（Flutter 公式） |
| バックアップ | path_provider | 2.1.7 | 書き出すファイルを置く一時フォルダ・メモの写真・表紙の写真を置くフォルダ |
| Markdown の書き出し | archive | 4.7.1 | 1冊1ファイルの Markdown を ZIP にまとめる |

### 開発用パッケージ

| パッケージ | バージョン | 用途 |
|---|---|---|
| flutter_lints | 6.0.0 | 静的解析のルール（`analysis_options.yaml` で strict-casts などを追加） |
| sqflite_common_ffi | 2.4.8 | テストで実際の SQLite を使う（DB・リポジトリのテスト） |
| flutter_native_splash | 2.4.8 | スプラッシュ画面の生成（`flutter_native_splash.yaml`） |
| flutter_launcher_icons | 0.14.4 | アプリアイコンの生成（`flutter_launcher_icons.yaml`） |

### 外部サービス

| サービス | 用途 |
|---|---|
| Google Books API | タイトル・ISBN での書籍検索（APIキーは `dart_defines.dev.json`・`dart_defines.prod.json` で渡す） |
| GitHub Pages | アプリ紹介ページ・プライバシーポリシー・利用規約（ソースは `pages/`） |
| GitHub Actions | CI（整形チェック・静的解析・テスト）と、GitHub Pages の公開（`pages/` を変えたとき） |

### ネイティブ（ビルド環境）

| プラットフォーム | 項目 | バージョン |
|---|---|---|
| Android | Gradle | 9.5.0 |
| Android | Android Gradle Plugin | 9.3.1 |
| Android | Kotlin | 2.4.20 |
| Android | Java（ソース・JVM ターゲット） | 17 |
| Android | compileSdk | 37（flutter_local_notifications が求める。Flutter の既定値がこれより大きければ、それに合わせる） |
| Android | targetSdk | 36（Flutter の既定値） |
| Android | minSdk | 24（Android 7.0。Flutter の既定値） |
| iOS | 最低対応バージョン | 17.6（アプリ本体・ウィジェットとも。Xcode のターゲットの設定） |
| iOS | Xcode（開発で使用） | 27.0 |

## 対応OS

| プラットフォーム | 最低バージョン             |
|---|---------------------|
| Android | 7.0 Nougat (API 24) |
| iOS | 17.6                |

## セットアップ

### 1. FVMのインストール

このプロジェクトは[FVM](https://fvm.app/)でFlutterバージョンを管理しています。

```bash
# macOS
brew tap leoafarias/fvm
brew install fvm
```

### 2. Flutterのセットアップ

```bash
# プロジェクトで指定されたFlutterバージョンをインストール
fvm install

# 依存パッケージを取得
fvm flutter pub get
```

### 3. APIキーの設定

書籍検索には Google Books API を使います。APIキーなしでも動きますが、利用回数の上限にすぐ達して検索が失敗しやすくなるため、APIキーを設定してください。

```bash
cp dart_defines.example.json dart_defines.dev.json   # 開発用
cp dart_defines.example.json dart_defines.prod.json  # 本番
# それぞれの GOOGLE_BOOKS_API_KEY にAPIキーを書く（同じキーでよい）
```

どちらも `.gitignore` に入っているので、コミットされません。`make setup` でも作れます（環境を分ける前の `dart_defines.json` があれば、そこからコピーします）。

APIキーは [Google Cloud コンソール](https://console.cloud.google.com/) で発行します。

1. プロジェクトを作成（または選択）する
2. 「APIとサービス」→「ライブラリ」で **Books API** を有効にする
3. 「APIとサービス」→「認証情報」→「認証情報を作成」→「APIキー」でキーを発行する
4. 発行したキーの「APIの制限」で **Books API** だけを許可する
   - 「アプリケーションの制限」は「なし」のままにする（iOS / Android の制限をかけると、現在の実装では検索が 403 で失敗する）

#### APIキーの管理

APIキーは Google Cloud コンソールだけで管理し、ほかの場所には保管しません。

- 必要になったら（PCの入れ替え、リポジトリのクローンし直しなど）、Google Cloud コンソールの「APIとサービス」→「認証情報」でキーを表示してコピーし、`dart_defines.dev.json`・`dart_defines.prod.json` を作り直す
- `dart_defines.dev.json`・`dart_defines.prod.json` はコミットしない。ビルドで作られる `ios/Flutter/Generated.xcconfig` などにもキーが（base64 で）入るので、中身を貼らない。キーをソースコード・Issue・PR・チャットなどに書かない
- キーが漏れた疑いがあるときは、「認証情報」でキーを再生成（または削除して新規発行）し、`dart_defines.dev.json`・`dart_defines.prod.json` を更新する

### 4. アプリの実行

```bash
fvm flutter run --flavor dev --dart-define-from-file=dart_defines.dev.json
```

`make run` でも同じように実行できます（`make` でコマンド一覧を表示）。

| コマンド | 内容 |
|---|---|
| `make setup` | 初回セットアップ（Flutter取得・依存パッケージ取得・`dart_defines.dev.json` と `dart_defines.prod.json` の作成） |
| `make run` / `make run-release` | デバッグ / リリースモードで実行（初期値は開発用。`DEVICE=<デバイスID>` で端末指定） |
| `make check` | 静的解析とテスト |
| `make test` | テスト（`TARGET=test/xxx_test.dart` で個別実行） |
| `make build-ios` / `make build-apk` | iOS / Android のビルド（初期値は開発用。本番は `FLAVOR=prod` を付ける） |
| `make build-ipa` / `make build-aab` | iOS / Android の配布用ビルド（いつも本番。`.aab` はリリース用の鍵が要る。[Android のリリース署名](docs/android-release-signing.md)） |
| `make install-ios` | iPhone に本番のリリース版を上書きで入れる（データは残す。つながっている iPhone を自動で選ぶ。2台以上なら `DEVICE=<デバイスID>`） |
| `make after-merge` | PR のマージ後に、`develop` を最新にし、マージ済みのローカルブランチを消し、iPhone に本番のリリース版を入れる |
| `make update-develop` | `make after-merge` のうち、`develop` の更新とマージ済みのローカルブランチの削除だけ（iPhone には入れない） |

Android Studio では、画面上部の実行構成で **Tsundoku Dev（開発用）** を選んで実行ボタンを押すと、`dart_defines.dev.json` が渡されます。本番は **Tsundoku（本番）** を選びます（どちらも `.run/`。本番は普段使いのアプリを上書きするので、普段の開発では選ばない）。

#### 開発用（dev）と本番（prod）

試しのビルドで普段使いのデータを壊さないよう、ビルドの種類（flavor）を分けている。2つは同じ端末に別のアプリとして入り、データも別になる。

| | dev（開発用） | prod（本番） |
|---|---|---|
| アプリ名 | Tsundoku Dev | Tsundoku |
| ID | `io.github.haino357.tsundoku.dev` | `io.github.haino357.tsundoku` |
| iOS の App Group | `group.io.github.haino357.tsundoku.dev` | `group.io.github.haino357.tsundoku` |
| アイコン | 朱色で、DEV の文字入り | インディゴ |
| API キー | `dart_defines.dev.json` | `dart_defines.prod.json` |
| 設定画面のバージョン | 「（開発用）」が付く | そのまま |

- `make` のコマンドも `fvm flutter ...` も、何も指定しなければ開発用になる（`pubspec.yaml` の `default-flavor`）。本番は `make run FLAVOR=prod` のように書く
- `make build-ipa`・`make build-aab`・`make install-ios`・`make after-merge` は、いつも本番
- 設定の場所: Android は `android/app/build.gradle` の `productFlavors`、iOS は `ios/Runner.xcodeproj` の構成（`Debug-dev`・`Release-prod` など）とスキーム（`dev`・`prod`。`Runner` は `dev` と同じ中身）、Dart は `lib/utils/app_environment.dart`
- iPad 対応: dev・prod とも iPhone と iPad の両方（`TARGETED_DEVICE_FAMILY = "1,2"`）。iPhone は縦向きだけ、iPad は4つの向きを使える。一度 iPad 対応で App Store に出すと後からやめられない
- 開発用のアイコンの作り直し方は `assets/icon/flutter_launcher_icons-dev.yaml` に書いている

### 5. 実機でアプリ単体で使う

デバッグビルドは PC の Flutter とつながっている間しか動きません（iOS ではホーム画面から起動すると落ちる）。実機で単体で使うときは、リリースビルドを入れます。

```bash
# USB でつないで、リリースビルドを上書きで入れる
make install-ios
# または、PC とつないだまま起動する（開発用のアプリ）
make run-release DEVICE=<デバイスID>
```

`make install-ios`（`scripts/after_merge.sh install`）は、次をまとめて行う。

1. つながっている iPhone を探す
2. 本番のリリース版をビルドする（`make build-ios FLAVOR=prod`）
3. 表示名・ID（本番の ID でなければ止める）・バージョン・カメラの使用目的・ウィジェット・API キー（値は表示しない）を確認する
4. `xcrun devicectl device install app` で上書きで入れる
5. 入れる前と後で、端末のデータベースの大きさ・更新日時が変わっていないことを確認する

PR をマージしたあとは `make after-merge` で、`develop` への切り替え・最新の取り込み・マージ済みのローカルブランチの削除のあとに、同じ手順で入れられる。コミットしていない変更があるときと、今のブランチの PR がマージされていないときは何もしない。

iPhone に入れなくてよいとき（ドキュメントだけの PR など）は `make update-develop` を使う。

Claude Code からは `/after-merge`（iPhone に入れるだけなら `/after-merge install`、develop の更新だけなら `/after-merge update`）で、同じコマンドを実行して結果を報告させられる（`.claude/commands/after-merge.md`）。

- **`flutter install` は使わない**。古いアプリを削除してから入れ直すため、**端末のデータが消える**
- `fvm flutter build ios` などを直接使うときは `--flavor prod --dart-define-from-file=dart_defines.prod.json` を付ける（付けないと開発用になり、APIキーも入らない）。`make build-ios` を使えば自動で付く
- iOS でビルド済みのアプリを上書きで入れる場合は `xcrun devicectl device install app --device <デバイスID> build/ios/iphoneos/Runner.app`
- iOS は無料の Apple ID で署名すると 7 日で起動できなくなる。その場合も上書きで入れ直せばデータは残る

## ドキュメント

- [FVMガイド](docs/fvm-guide.md) - FVMの詳細な使い方
- [開発の効率化の記録](docs/development-workflow.md) - スラッシュコマンド・make・CI・Issue の運用など
- [Android のリリース署名](docs/android-release-signing.md) - Google Play に出す `.aab` の署名鍵の作り方・保管
- [Android ビルドツール](docs/ANDROID_BUILD_TOOLS.md) - Gradle・AGP・Kotlin の設定の場所と上げ方
- [Flutter Lint ガイド](docs/flutter-lint-guide.md) - `analysis_options.yaml` のルールの説明
- [Riverpod + Hooks ガイド](docs/riverpod-guide.md) - このプロジェクトでの Provider・Hooks の書き方
- [アプリ紹介ページ](https://haino357.github.io/book_manager/) / [プライバシーポリシー](https://haino357.github.io/book_manager/privacy.html) / [利用規約](https://haino357.github.io/book_manager/terms.html) / [サポート](https://haino357.github.io/book_manager/support.html) - GitHub Pages（ソースは `pages/`）
