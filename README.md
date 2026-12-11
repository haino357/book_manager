# book_manager

書籍管理アプリケーション

## 開発環境

| 項目 | バージョン |
|---|---|
| Flutter | 3.50.2 (stable) |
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

### 3. アプリの実行

```bash
fvm flutter run
```

## ドキュメント

- [FVMガイド](docs/fvm-guide.md) - FVMの詳細な使い方
- [アプリ紹介ページ](https://haino357.github.io/book_manager/) / [プライバシーポリシー](https://haino357.github.io/book_manager/privacy.html) / [利用規約](https://haino357.github.io/book_manager/terms.html) - GitHub Pages（ソースは `pages/`）
