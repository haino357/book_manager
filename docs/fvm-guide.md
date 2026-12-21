# FVM (Flutter Version Management) ガイド

## FVMとは

FVMはFlutterのバージョンをプロジェクトごとに管理できるツールです。このプロジェクトは FVM 3 系で管理しています。

## このプロジェクトのバージョン

- 使う Flutter のバージョンは **`.fvmrc` が正**です。CI（`.github/workflows/ci.yml`）も `.fvmrc` から読み込みます
- 今のバージョン（Flutter・Dart）は README の「技術スタック」の表に書いています。この資料には数字を書きません（バージョンを上げたときにずれないようにするため）

```bash
# .fvmrc のバージョンを確かめる
cat .fvmrc

# 今のプロジェクトで使っているバージョン
fvm flutter --version
```

## インストール

```bash
# Homebrewでインストール（macOS）
brew tap leoafarias/fvm
brew install fvm

# または dart pub でインストール
dart pub global activate fvm
```

## 初回の準備

```bash
# .fvmrc のバージョンの Flutter を入れる（引数は付けない）
fvm install

# 依存パッケージを取得
fvm flutter pub get
```

`make setup` を使うと、上の2つと `dart_defines.dev.json`・`dart_defines.prod.json` の作成をまとめて行います。

## コマンドの実行

Flutter・Dart のコマンドは、必ず `fvm` を付けて実行します（付けないと、端末全体に入っている別のバージョンが使われることがあります）。

```bash
fvm flutter run --flavor dev --dart-define-from-file=dart_defines.dev.json
fvm flutter pub get
fvm dart format lib test
fvm dart run build_runner build --delete-conflicting-outputs
```

よく使うものは `make` にまとめています（一覧は `make help`、または README の「アプリの実行」）。

## バージョンを上げる手順

```bash
# 1. 使える版を確かめる
fvm releases

# 2. プロジェクトのバージョンを変える（未インストールなら入れる）
fvm use <バージョン>

# 3. 依存パッケージを取り直し、解析・テストを通す
fvm flutter pub get
make check
```

`fvm use` のあとに、次も確かめて直します。

- [ ] `.fvmrc` が新しいバージョンになった
- [ ] `.vscode/settings.json` の `dart.flutterSdkPath` が `.fvm/versions/<新しいバージョン>` になった（FVM が自動で書き換える）
- [ ] README の「技術スタック」の表（Flutter・Dart のバージョン）
- [ ] 必要なら `pubspec.yaml` の `environment`（`sdk`・`flutter` の下限）
- [ ] iOS（`fvm flutter build ios`）・Android のビルドが通る

## ファイルとフォルダ

| ファイル/フォルダ | 説明 | Git |
|---|---|---|
| `.fvmrc` | プロジェクトの Flutter のバージョン（CI もこのバージョンを使う） | 管理する |
| `.fvm/` | FVM が作るフォルダ | 無視（`.gitignore`） |
| `.fvm/versions/<バージョン>` | Flutter SDK へのリンク。VS Code はここを使う | 無視 |
| `.fvm/flutter_sdk` | 今のバージョンの Flutter SDK へのリンク。Android Studio はここを使う | 無視 |
| `.fvm/fvm_config.json` | 古い FVM（2 系）との互換のためのファイル | 無視 |

SDK の本体は、プロジェクトの外のキャッシュ（`~/fvm/versions/`）に置かれます。

## IDEの設定

### VS Code

`.vscode/settings.json` の `dart.flutterSdkPath` は、`fvm use` のときに FVM が自動で書き換えます。手で書く必要はありません。

```json
{
  "dart.flutterSdkPath": ".fvm/versions/<バージョン>"
}
```

### Android Studio / IntelliJ

1. `Settings` > `Languages & Frameworks` > `Flutter` を開く
2. `Flutter SDK path` に次を設定する（バージョンを上げてもリンク先が変わるだけなので、設定し直さなくてよい）
   ```
   /プロジェクトのパス/.fvm/flutter_sdk
   ```

## 確認とトラブルシューティング

```bash
# 設定の状態を表示する（.fvmrc・VS Code の設定・.gitignore など）
fvm doctor

# 入っているバージョンの一覧（Local に ● が付いたものがこのプロジェクトのバージョン）
fvm list
```

### 使わなくなったバージョンを消す

SDK は1つで数 GB あります。ほかのプロジェクトで使っていないバージョンは消せます。

```bash
# 特定のバージョンを消す
fvm remove <バージョン>

# キャッシュをすべて消す（全プロジェクトで fvm install のやり直しになる）
fvm destroy
```

### `fvm list` で「Need setup」と出る

SDK のはじめの準備（Dart SDK の取得など）がまだという表示です。`fvm flutter` を一度実行すれば済みます。`fvm install --setup` で入れると、はじめから準備されます。
