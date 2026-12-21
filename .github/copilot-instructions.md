# Copilot Instructions

このプロジェクトは Flutter 製の書籍管理アプリ（Tsundoku）です。コードの生成・補完・レビューの前に、次のファイルを読んで、その規約に従ってください。

**規約の正はリポジトリ直下の [`CLAUDE.md`](../CLAUDE.md) です。** 2か所に同じことを書くとずれていくため、このファイルには規約を書きません。規約を変えるときは `CLAUDE.md` を直します。

## 読むファイル

| ファイル | 内容 |
|---|---|
| [`CLAUDE.md`](../CLAUDE.md) | 開発環境（FVM）、アーキテクチャ、コーディング規約、Git 規約、文言（`AppStrings`）・色（`colorScheme`）・ログ（`AppLogger`）・SnackBar（`actionSnackBar()`）の決まり |
| [`docs/riverpod-guide.md`](../docs/riverpod-guide.md) | Provider・Hooks の書き方（コード生成は使わず、手で書く） |
| [`docs/flutter-lint-guide.md`](../docs/flutter-lint-guide.md) | `analysis_options.yaml` の lint ルール |
| [`docs/development-workflow.md`](../docs/development-workflow.md) | make・CI・Issue の運用 |

## 特に守ること（詳しくは CLAUDE.md）

- コマンドは `fvm flutter ...` / `fvm dart ...` で実行する
- UI は `package:material_ui/material_ui.dart` を使う（`package:flutter/material.dart` は使わない）
- コメント・UI テキスト・ドキュメント・PR レビューは日本語、コードの名前は英語
