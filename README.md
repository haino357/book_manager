# book_manager

書籍管理アプリケーション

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

## ドキュメント

- [FVMガイド](docs/fvm-guide.md) - FVMの詳細な使い方
- [アプリ紹介ページ](https://haino357.github.io/book_manager/) / [プライバシーポリシー](https://haino357.github.io/book_manager/privacy.html) / [利用規約](https://haino357.github.io/book_manager/terms.html) - GitHub Pages（ソースは `pages/`）
