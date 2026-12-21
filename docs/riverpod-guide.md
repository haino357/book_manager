# Riverpod + Hooks ガイド

このプロジェクトでは状態管理に Riverpod と Flutter Hooks を使用しています。

## パッケージ

| パッケージ | 用途 |
|---|---|
| `hooks_riverpod` | Riverpod + Hooks統合 |
| `flutter_hooks` | React風のHooks |
| `riverpod_annotation` | コード生成用アノテーション（導入済みだが未使用） |
| `riverpod_generator` | Provider自動生成（導入済みだが未使用） |
| `build_runner` | コード生成実行（導入済みだが未使用） |

このプロジェクトでは **Provider を手で書いて** おり、`@riverpod` のコード生成は使っていません。新しい Provider も、下の「Provider定義」の形で手で書きます。

## 基本的な使い方

### 1. HookConsumerWidget

Hooks を使う画面は `HookConsumerWidget`、Hooks が要らない画面は `ConsumerWidget` を使用：

```dart
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart'; // flutter/material.dart ではなくこちら

class MyWidget extends HookConsumerWidget {
  const MyWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Hooksを使用
    final counter = useState(0);

    // Providerを使用
    final user = ref.watch(userProvider);

    return Text('Count: ${counter.value}');
  }
}
```

### 2. Provider定義

データの流れは Screen → Provider → Repository → DatabaseHelper。Provider は `lib/providers/` に置き、DB には Repository を通して触る。

```dart
// lib/providers/books_provider.dart より（一部）

/// リポジトリ（Provider）
final bookRepositoryProvider = Provider<BookRepository>((ref) {
  return BookRepository(coverStorage: ref.read(coverImageStorageProvider));
});

/// 画面の小さな状態（StateProvider）
final favoriteOnlyFilterProvider = StateProvider<bool>((ref) => false);

/// 一覧と、その変更（AsyncNotifier）
class BooksNotifier extends AsyncNotifier<List<Book>> {
  @override
  Future<List<Book>> build() async {
    return await ref.read(bookRepositoryProvider).getAllBooks();
  }

  Future<void> toggleFavorite(Book book) async {
    await ref
        .read(bookRepositoryProvider)
        .updateBook(book.copyWith(isFavorite: !book.isFavorite));
    ref.invalidateSelf(); // データを変えたら取り直す
  }
}

final booksProvider = AsyncNotifierProvider<BooksNotifier, List<Book>>(() {
  return BooksNotifier();
});

/// 引数ごとの読み込み（FutureProvider.family）
final readingHistoriesProvider =
    FutureProvider.family<List<ReadingHistory>, String>((ref, bookId) async {
      final repository = ref.read(readingHistoryRepositoryProvider);
      return await repository.getHistoriesByBookId(bookId);
    });
```

使い分け:

| 種類 | 使う場面 | 例 |
|---|---|---|
| `Provider` | Repository・サービスなど、状態を持たないもの | `bookRepositoryProvider` |
| `StateProvider` | 絞り込みなど、画面の小さな状態 | `favoriteOnlyFilterProvider` |
| `NotifierProvider` | 同期の状態と、その変更 | 本棚の表示・並び順の設定 |
| `AsyncNotifierProvider` | DB から読む一覧と、その変更 | `booksProvider` |
| `FutureProvider`（`.family`） | 読むだけの非同期の値（引数ごと） | `readingHistoriesProvider` |

## よく使うHooks

| Hook | 用途 |
|---|---|
| `useState` | ローカルステート管理 |
| `useEffect` | 副作用（初期化・クリーンアップ） |
| `useMemoized` | 値のメモ化 |
| `useCallback` | コールバックのメモ化 |
| `useTextEditingController` | TextFieldのコントローラー |
| `useAnimationController` | アニメーションコントローラー |
| `useFocusNode` | フォーカス管理 |

## Hooks使用例

### useState

```dart
class CounterWidget extends HookConsumerWidget {
  const CounterWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = useState(0);

    return ElevatedButton(
      onPressed: () => count.value++,
      child: Text('Count: ${count.value}'),
    );
  }
}
```

### useEffect

```dart
class TimerWidget extends HookConsumerWidget {
  const TimerWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seconds = useState(0);

    useEffect(() {
      final timer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => seconds.value++,
      );
      return timer.cancel; // クリーンアップ
    }, const []); // 空配列 = 初回のみ実行

    return Text('Seconds: ${seconds.value}');
  }
}
```

### useTextEditingController

```dart
class SearchWidget extends HookConsumerWidget {
  const SearchWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = useTextEditingController();

    return TextField(
      controller: controller,
      decoration: const InputDecoration(hintText: 'Search...'),
    );
  }
}
```

## ディレクトリ構成

```
lib/
├── screens/       → 画面（ConsumerWidget / HookConsumerWidget）
├── providers/     → 状態管理（Provider・Notifier）
├── repositories/  → データアクセス層（DatabaseHelper を使う）
├── models/        → 不変データモデル
├── widgets/       → 再利用できるウィジェット
├── services/      → 外部 API・ファイルなど
├── database/      → SQLite（DatabaseHelper）
├── constants/     → 表示文言（AppStrings）
└── utils/         → ユーティリティ
```

詳しくは `CLAUDE.md` の「アーキテクチャ」を見る。

## 参考リンク

- [Riverpod 公式ドキュメント](https://riverpod.dev/)
- [Flutter Hooks](https://pub.dev/packages/flutter_hooks)
- [hooks_riverpod](https://pub.dev/packages/hooks_riverpod)
