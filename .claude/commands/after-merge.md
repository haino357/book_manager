---
description: PR のマージ後に develop を最新にし、マージ済みのブランチを消し、iPhone に本番（prod）のリリース版を入れて報告する
argument-hint: "[install|update]（install: iPhone に入れるだけ / update: develop の更新だけ）"
allowed-tools: Bash(make after-merge), Bash(make update-develop), Bash(make install-ios), Bash(make install-ios DEVICE=*), Bash(git log:*), Bash(git status:*), Bash(gh pr list:*), Bash(gh pr view:*), Bash(xcrun devicectl list devices:*)
---

PR のマージ後の作業を、`make` のコマンドで実行して結果を報告する。手順そのものは `scripts/after_merge.sh` に任せ、ここで手順を増やしたり、別の方法で同じことをしたりしない。

## 実行するコマンド

- 引数が無いとき: `make after-merge`
  - develop に切り替えて最新を取り込み、マージ済みのローカルブランチを消してから、iPhone に本番（prod）のリリース版を入れる
- 引数が `install` のとき: `make install-ios`
  - iPhone に本番（prod）のリリース版を入れるだけ
- 引数が `update` のとき: `make update-develop`
  - develop に切り替えて最新を取り込み、マージ済みのローカルブランチを消すだけ（iPhone には入れない）
- 引数がこれ以外のとき: 何も実行せず、使える引数（なし・`install`・`update`）を伝える

引数: $ARGUMENTS

ビルドに数分かかるので、Bash の timeout は 900000 にする。

## 報告すること（日本語）

うまくいったとき:
- 入れたコミット（`git log --oneline -1` の内容）。`make after-merge`・`make update-develop` なら、取り込んだ PR の番号とタイトルも
- 消したブランチ
- `make update-develop` のときは、ここまでで終わり（以下のアプリ・iPhone のことは報告しない）
- アプリの表示名・ID・バージョン。カメラの使用目的・ウィジェット・API キーが入っていたこと
- iPhone のデータ（大きさ・更新日時）が入れる前と後で変わっていないこと
- 取り込んだ PR の内容から、実機で試すとよいこと（1〜3個）

止まったとき（スクリプトが赤い文字で理由を出して終わる）:
- 止まった理由と、次にどうすればよいかを説明する
  - **コミットしていない変更がある**: `git status` で何が変わっているかを見せる。勝手にコミット・破棄しない
  - **今のブランチの PR がマージされていない**: `gh pr view` で PR の状態を見せる
  - **iPhone が1台ではない**: `xcrun devicectl list devices` でつながっている端末を見せ、`DEVICE=<デバイスID>` で指定するよう伝える。指定されたら `make install-ios DEVICE=<デバイスID>` を実行する
  - **データベースの大きさ・更新日時が変わった**: データが消えた可能性があるので、すぐに知らせ、アプリを開いて本が残っているか確かめてもらう
  - **本番のアプリではない**: 開発用（dev）がビルドされている。`make install-ios` をそのまま使ったかを確かめて伝える
  - **ビルドの失敗・API キーが入っていない**: エラーの要点を伝える。`dart_defines.prod.json` の中身（API キー）は読まない・表示しない

## してはいけないこと

- `flutter install` を使う（アプリのデータが消える）
- PR をマージする、push する
- 止まった原因を直すために、ユーザーに聞かずにファイルを変える・コミットする・ブランチを消す
