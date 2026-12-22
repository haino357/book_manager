# CLAUDE.md

このファイルはClaude Codeがプロジェクトを理解するためのガイドです。

## プロジェクト概要

Flutter製の書籍管理アプリ。本の登録・ステータス管理・メモ・統計機能を提供する。

## 開発環境

- Flutter stable（FVMで管理、バージョンは `.fvmrc` に従う）
- バージョン管理: FVM
- コマンドは必ず `fvm flutter ...` / `fvm dart ...` で実行すること

## よく使うコマンド

```bash
fvm flutter pub get           # 依存パッケージ取得
fvm dart format lib test      # コード整形（CIで未整形だと失敗）
fvm flutter analyze           # 静的解析
fvm flutter test              # 全テスト実行
fvm flutter test test/widget_test.dart  # 個別テスト実行
fvm dart run build_runner build --delete-conflicting-outputs  # コード生成
make run                      # アプリ実行（開発用 dev。本番は FLAVOR=prod）
make install-ios              # iPhone に本番（prod）のリリース版を上書きで入れる（データは残す）
make after-merge              # PR のマージ後: develop を最新に・マージ済みブランチ削除・iPhone に本番（prod）を入れる
make update-develop           # PR のマージ後: develop を最新に・マージ済みブランチ削除だけ（iPhone に入れない）
```

開発用（dev、`Tsundoku Dev`）と本番（prod、`Tsundoku`）は別のアプリ（flavor）。何も指定しなければ dev になる。試しのビルドは dev で行い、prod は普段使いのデータが入っているので、明示されたときだけ使う。Dart で環境を見るときは `AppEnvironment.current`（`lib/utils/app_environment.dart`）を使う。

PR のマージ後の作業は `make after-merge`（Claude Code からは `/after-merge`）にまとめている。手順を変えるときは `scripts/after_merge.sh` を直す。

開発を効率化する仕組み（コマンド・CI・Issue の運用など）は `docs/development-workflow.md` に記録している。仕組みを足したり変えたりしたら、そこも直す。

## アーキテクチャ

Riverpod + Flutter Hooks を採用。主要4層 + 補助ディレクトリで構成:

```
lib/
├── screens/       → 画面（ConsumerWidget / HookConsumerWidget） ┐
├── providers/     → 状態管理（AsyncNotifier等）         │ 主要4層
├── repositories/  → データアクセス層                     │
├── models/        → 不変データモデル（fromMap/toMap等）  ┘
├── widgets/       → 再利用可能なウィジェット              ┐
├── services/      → 外部API連携                         │ 補助
├── database/      → SQLite（DatabaseHelper）            │
├── constants/     → 表示文言（AppStrings）               │
└── utils/         → ユーティリティ                       ┘
```

### データフロー

Screen → `ref.watch(provider)` → Provider → `ref.read(xxxRepositoryProvider)` → Repository → DatabaseHelper

### 状態更新

データ変更後は `ref.invalidateSelf()` で再取得する。

## コーディング規約

### 厳守ルール

- シングルクォート（`'text'`）
- package importのみ（`import 'package:book_manager/...'`、相対import禁止）
- UI は `package:material_ui/material_ui.dart` を使う（`package:flutter/material.dart` は使わない）
- 変数は `final` を優先
- Widget生成時は `const` を検討
- 戻り値型を常に宣言
- `@override` アノテーション必須
- `super` パラメータを使用（`super.key`）
- `print()` 禁止 → ログは `AppLogger`（`lib/utils/app_logger.dart`）を使う。ファイルごとに `const _log = AppLogger('タグ');` を置き、`_log.info()` / `_log.error('…', e, stackTrace)` のように書く（リリース版は warning 以上だけを出す）。API キーやメモの本文などはログに書かない
- strict-casts / strict-raw-types 有効

### 非同期処理

- `async void` 禁止 → `Future<void>` を返す
- await不要なFutureは `unawaited()` でラップ
- Futureを無視しない（`discarded_futures`）
- StreamSubscription / Sink は必ず解放

### スタイル

- if/for/while に常に `{}`
- クラス内でコンストラクタを最初に配置
- importは `directives_ordering` に従い整列

## 主要パターン

### Widget

```dart
// Hooksが不要な場合は ConsumerWidget を使用
class MyScreen extends HookConsumerWidget {
  const MyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = useTextEditingController();
    final booksAsync = ref.watch(booksProvider);
    return booksAsync.when(
      data: (books) => ...,
      loading: () => const CircularProgressIndicator(),
      error: (error, stack) => ...,
    );
  }
}
```

### Model（nullableフィールドのcopyWithにはセンチネルパターン）

```dart
// ファイル先頭にトップレベルで定義
const _sentinel = Object();

// クラス内の copyWith メソッド
Book copyWith({Object? memo = _sentinel}) {
  return Book(memo: memo == _sentinel ? this.memo : memo as String?);
}
```

## データベース

- SQLite（sqflite）+ UUID
- DatabaseHelperはシングルトン
- スキーマバージョン管理で `_onUpgrade()` によるマイグレーション

## Git規約

- ベースブランチ: `develop`
- ブランチ命名: `feature/機能名`, `fix/バグ内容`, `refactor/対象`, `docs/内容`
- コミットメッセージ: `種別: 変更内容の要約`（feat / fix / docs / refactor / test / chore）

## 言語

- コード（変数名・関数名・クラス名）: **英語**
- UIテキスト・コメント・ドキュメント・PRレビュー: **日本語**
- 画面に表示する文言は `lib/constants/app_strings.dart` の `AppStrings` に定義し、コードに直接書かない（値を埋め込む文言は関数にする。ログ（`AppLogger`）/ `assert` のメッセージは対象外）
- 色は `Theme.of(context).colorScheme` の役割の色（`onSurfaceVariant`・`outline` など）を使い、`Colors.grey` などを直接使わない（ダークモードで読めなくなるため。テーマは `lib/utils/app_theme.dart`。表紙の上に重ねる黒・白などテーマに関係なく同じ色にしたいものは除く）
- 広い画面（iPad など）での並べ方は、「iPad かどうか」ではなく使える幅で切り替える。切り替える幅は `Breakpoints`（`lib/utils/breakpoints.dart`）にまとめる。文章を読む・入力する画面のスクロールする部品は `ReadableWidth`（`lib/widgets/readable_width.dart`）で幅に上限を付ける。dev・prod とも iPad に対応しているので、画面を足すときは広い幅でも崩れないか確かめる
- ボタン（取り消す など）付きの SnackBar は `actionSnackBar()`（`lib/widgets/action_snack_bar.dart`）で作る（`SnackBar` に `action` を付けると、初期値では時間がたっても消えないため）
