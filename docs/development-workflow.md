# 開発の効率化の記録

このプロジェクトで、開発の手間を減らすために入れた仕組みの記録。何があり、なぜそうしているかを残す。仕組みを足したり変えたりしたら、ここも直す。

## Claude Code のスラッシュコマンド

| コマンド | 内容 | 置き場所 |
|---|---|---|
| `/after-merge` | PR のマージ後に、develop を最新にし、マージ済みのブランチを消し、iPhone にリリース版を入れる | リポジトリ（`.claude/commands/after-merge.md`） |
| `/after-merge install` | iPhone にリリース版を入れるだけ | 同上 |
| `/after-merge update` | develop を最新にし、マージ済みのブランチを消すだけ（iPhone には入れない） | 同上 |
| `/issue <内容>` | Issue を作り、ラベル・担当・プロジェクト・優先度・サイズまで付ける | 開発者の手元（`~/.claude/commands/issue.md`） |

### `/after-merge`（`.claude/commands/after-merge.md`）

PR のマージ後の作業を1回で済ませる。`/after-merge install` なら iPhone に入れるだけ、`/after-merge update` なら develop の更新だけ（ドキュメントだけの PR など、アプリを入れなくてよいとき）。

- 手順そのものは `scripts/after_merge.sh` に任せ、コマンドは「実行して報告する」だけにしている。手順を変えるときはスクリプトだけを直せばよい
- 実行してよいコマンドを `allowed-tools` で限っている（`make after-merge`・`make update-develop`・`git log`・`gh pr view` など）
- 止まったときの理由ごとに、何を見せるかを決めてある（コミットしていない変更・マージされていない PR・iPhone が2台以上・データの変化・ビルドの失敗）
- してはいけないこと（`flutter install`・マージ・push・聞かずにファイルを直す）を書いてある

### `/issue`（`~/.claude/commands/issue.md`・開発者の手元）

Issue を作り、ラベル・担当・プロジェクト・優先度・サイズまで付けて報告する。例: `/issue 本棚の並び替えに更新日を足す`。手元の設定に置いているので、ほかのリポジトリでも使える。

- 作る前に、重複する Issue と関係するコードを調べる。本文に書くファイル・関数の名前はコードにあることを確かめる
- 方針が分かれる点だけ、作る前に聞く
- 本文は「概要」「背景」「やること」「検討したが入れないもの」「関連Issue」の形
- プロジェクト・項目（Priority・Size）・選択肢の ID は書き写さず、毎回 `gh` で名前から引く（どのリポジトリでも動くように）
- 優先度・サイズ・期限のラベルは見立てで付け、理由を添えて報告する。変えたいときは言って直す

## Makefile とスクリプト

### `Makefile`

長い `fvm flutter ...` を短い名前で実行する。コマンドの一覧は [README の「アプリの実行」](../README.md#4-アプリの実行) の表を見る。ターミナルで `make`（または `make help`）と打っても、`Makefile` の説明から一覧が出る。

- 開発用（dev）と本番（prod）を `FLAVOR` で選ぶ。初期値は dev で、本番は `FLAVOR=prod` と書いたときだけ（ストア用の `build-ipa`・`build-aab` と、iPhone に入れる `install-ios`・`after-merge` はいつも本番）
- 環境ごとの API キー（`dart_defines.dev.json`・`dart_defines.prod.json`）を毎回自動で付ける。ファイルが無いとき・`FLAVOR` の書き間違いは実行前に止める（`check-defines`）
- `make build-aab` は、Android のリリース用の鍵があるかをビルド前に確かめる（`check-android-signing`）

### `scripts/after_merge.sh`

- コミットしていない変更が無いこと・今のブランチの PR がマージ済みであることを確かめてから、develop を最新にし、マージ済みのローカルブランチを消す
- つながっている iPhone が1台なら自動で選ぶ（2台以上なら `DEVICE=<デバイスID>`）
- 本番（prod）をビルドし、ID が本番のものでなければ止める
- ビルドしたアプリの中身（表示名・ID・バージョン・カメラの使用目的・ウィジェット・API キー）を確かめる。API キーの値は表示しない
- `flutter install` はデータを消すので使わず、`xcrun devicectl device install app` で上書きする
- 入れる前と後で、端末のデータベースの大きさ・更新日時を比べ、データが消えていないことを確かめる

## AI 向けのルール

- **`CLAUDE.md`**（Claude Code 向け）: FVM、4層の作り、コーディング規約、Git の決まり、`AppStrings`・`colorScheme`・`AppLogger`・`actionSnackBar()` を使う決まりなど。毎回同じことを伝えずに済むようにしている
- 不具合を直したら、同じ間違いを防ぐ決まりを足す（例: #123 の「消えない SnackBar」のあとに `actionSnackBar()` の決まりを足した）
- **`.github/copilot-instructions.md`**（GitHub Copilot 向け）: 規約は書かず、`CLAUDE.md` と `docs/` の資料を読むよう案内するだけにしている（2か所に書くとずれていくため。規約を変えるときは `CLAUDE.md` だけを直す）

## Claude Code の設定（開発者の手元）

リポジトリには入っていない、開発者の手元の設定。

- **auto モード**で確認なしに進める。危ない操作は `~/.claude/settings.json` の deny で止める（`git push`・`git reset`・`git rebase`・`rm`・`sudo`・`curl`、鍵やトークンのファイルを読むことなど）。push は必ず人が判断する
- **メモリ**に、会話をまたいで守ることを残している
  - `flutter install` は実機のデータを消すので使わない
  - ブランチは `--no-track` で作る（`origin/develop` を追跡すると、push が develop に直接入るため）
  - PR を作ったら、閉じる Issue をプロジェクトで「In review」にする
  - リリースは `release/x.y.z` を develop から作り、main への PR・タグ・develop へのマージで進める
- **Swift の LSP プラグイン**で、iOS 側（ウィジェットなど）のコードも読めるようにしている

## CI と GitHub

- **CI**（`.github/workflows/ci.yml`）: PR と push のたびに、整形（`dart format`）・静的解析・テストを実行する。Flutter のバージョンは `.fvmrc` から読み、手元と CI でそろえる
- **GitHub Pages**（`.github/workflows/pages.yml`）: `pages/` を変えると、紹介・プライバシーポリシー・利用規約・サポートのページを自動で公開する
- **Dependabot**（`.github/dependabot.yml`）: pub パッケージと GitHub Actions の更新の PR を毎週作る
- **Issue・PR のテンプレート**: 空の Issue は作れないようにし、バグ報告・機能要望の型を使う。質問は Discussions へ
- **lint**（`analysis_options.yaml`）: `strict-casts`・`strict-raw-types` で型の間違いを早く見つける

## Issue とプロジェクトの運用

- `gh` コマンドで、Issue の作成・ラベル・担当（`haino357`）・プロジェクト「book manager project」への追加・Priority・Size の設定まで行う
- プロジェクトの Status は Backlog → Ready → In progress → In review → Done
- ラベルの優先度は期限で決める

  | ラベル | 期限 |
  |---|---|
  | `priority:P1` | 本日中 |
  | `priority:P2` | 3日以内 |
  | `priority:P3` | 1週間以内 |
  | `priority:P4` | 2週間以内 |
  | `priority:P5` | 1ヶ月以内 |
  | `priority:long-term` | 期限なし |

- Issue の本文は「背景」「やること（チェックリスト）」「検討したが入れないもの」「関連Issue」の形にそろえ、判断の理由をあとから追えるようにする

## これから直したいこと

- [ ] `scripts/after_merge.sh` が、iPhone への書き込みに失敗しても「完了」と出す。`App installed` が出なければ止める
- [ ] ファイルを書いたあとに `dart format` を自動でかける Claude Code の hook を足す（CI の整形の失敗を防ぐ）
