# book_manager

<img src="assets/icon/app_icon.png" alt="アプリアイコン" width="96">

本の登録から読書記録・メモ・統計まで、端末内だけで管理できる Flutter 製の読書管理アプリ（iOS / Android）。

## 主な機能

| 機能 | 内容 |
|---|---|
| かんたん登録 | タイトルや ISBN で検索すると、書名・著者・表紙画像・価格を自動で入力できる（Google Books API）。手入力でも登録できる |
| 読書ステータス | 「未購入」「積読」「読書中」「読了」の4つで管理。「購入した」ボタンで未購入から積読へ移せる |
| 本棚 | ステータス・お気に入り・キーワードで絞り込み。ステータスごとの冊数と合計金額も表示する |
| お気に入り | 一覧・詳細画面のハートボタンで付け外しできる |
| 評価 | 読了した本を星 1〜5 で評価できる |
| 読書履歴・再読 | 読み始めた日・読み終えた日を記録。「もう一度読む」で再読の記録も残せる |
| 読書メモ | 読書メモ・フレーズ・要約・感想・語彙・TODO の6種類。ページ数や章も一緒に残せる |
| 購入情報 | 形態（紙・電子・オーディオ）、購入先、読み放題サービス、購入日、支払額を記録。1冊に複数記録できる |
| 読書カレンダー | 読んだ日を記録し、月ごとの読書日数と連続読書日数を表示する |
| 統計 | 登録冊数、ステータス別の内訳（円グラフ）、月別・年別の読了冊数（棒グラフ） |

登録したデータは端末内（SQLite）にだけ保存し、サーバーには送りません。アカウント登録も不要です。ネットワークを使うのは、書籍検索と表紙画像の表示だけです。

> **注意**: データは端末内だけにあるため、アプリを削除するとデータも消えます（バックアップ機能は [#24](https://github.com/haino357/book_manager/issues/24) で対応予定）。

## 技術スタック

| 分類 | 使用技術 |
|---|---|
| フレームワーク | Flutter（[FVM](https://fvm.app/) でバージョン管理） |
| 状態管理 | Riverpod（hooks_riverpod）+ Flutter Hooks |
| データベース | SQLite（sqflite） |
| グラフ | fl_chart |
| 書籍検索 | Google Books API |

## 開発環境

| 項目 | バージョン |
|---|---|
| Flutter | `.fvmrc` で指定（stable）。CI も同じバージョンを使う |
| Dart | 3.14.0 |

## 対応OS

| プラットフォーム | 最低バージョン             |
|---|---------------------|
| Android | 7.0 Nougat (API 24) |
| iOS | 15.0                |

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
cp dart_defines.example.json dart_defines.json
# dart_defines.json の GOOGLE_BOOKS_API_KEY にAPIキーを書く
```

`dart_defines.json` は `.gitignore` に入っているので、コミットされません。

APIキーは [Google Cloud コンソール](https://console.cloud.google.com/) で発行します。

1. プロジェクトを作成（または選択）する
2. 「APIとサービス」→「ライブラリ」で **Books API** を有効にする
3. 「APIとサービス」→「認証情報」→「認証情報を作成」→「APIキー」でキーを発行する
4. 発行したキーの「APIの制限」で **Books API** だけを許可する
   - 「アプリケーションの制限」は「なし」のままにする（iOS / Android の制限をかけると、現在の実装では検索が 403 で失敗する）

#### APIキーの管理

APIキーは Google Cloud コンソールだけで管理し、ほかの場所には保管しません。

- 必要になったら（PCの入れ替え、リポジトリのクローンし直しなど）、Google Cloud コンソールの「APIとサービス」→「認証情報」でキーを表示してコピーし、`dart_defines.json` を作り直す
- `dart_defines.json` はコミットしない。キーをソースコード・Issue・PR・チャットなどに書かない
- キーが漏れた疑いがあるときは、「認証情報」でキーを再生成（または削除して新規発行）し、`dart_defines.json` を更新する

### 4. アプリの実行

```bash
fvm flutter run --dart-define-from-file=dart_defines.json
```

`make run` でも同じように実行できます（`make` でコマンド一覧を表示）。

| コマンド | 内容 |
|---|---|
| `make setup` | 初回セットアップ（Flutter取得・依存パッケージ取得・`dart_defines.json` 作成） |
| `make run` / `make run-release` | デバッグ / リリースモードで実行（`DEVICE=<デバイスID>` で端末指定） |
| `make check` | 静的解析とテスト |
| `make test` | テスト（`TARGET=test/xxx_test.dart` で個別実行） |
| `make gen` | コード生成（build_runner） |
| `make build-ipa` / `make build-aab` | iOS / Android の配布用ビルド |

Android Studio では、実行構成 **book_manager**（`.run/book_manager.run.xml`）を選んで実行ボタンを押すと、`dart_defines.json` が渡されます。

### 5. 実機でアプリ単体で使う

デバッグビルドは PC の Flutter とつながっている間しか動きません（iOS ではホーム画面から起動すると落ちる）。実機で単体で使うときは、リリースビルドを入れます。

```bash
# USB でつないで、リリースビルドを上書きで入れる
make run-release DEVICE=<デバイスID>
```

- **`flutter install` は使わない**。古いアプリを削除してから入れ直すため、**端末のデータが消える**
- `fvm flutter build ios` などを直接使うときは `--dart-define-from-file=dart_defines.json` を付ける（付けないと APIキーが入らない）。`make build-ios` を使えば自動で付く
- iOS でビルド済みのアプリを上書きで入れる場合は `xcrun devicectl device install app --device <デバイスID> build/ios/iphoneos/Runner.app`
- iOS は無料の Apple ID で署名すると 7 日で起動できなくなる。その場合も上書きで入れ直せばデータは残る

## ドキュメント

- [FVMガイド](docs/fvm-guide.md) - FVMの詳細な使い方
- [アプリ紹介ページ](https://haino357.github.io/book_manager/) / [プライバシーポリシー](https://haino357.github.io/book_manager/privacy.html) / [利用規約](https://haino357.github.io/book_manager/terms.html) - GitHub Pages（ソースは `pages/`）
