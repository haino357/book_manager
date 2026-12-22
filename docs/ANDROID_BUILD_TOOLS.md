# Android ビルドツール バージョン情報

このドキュメントでは、プロジェクトで使用している Android ビルドツールのバージョンと設定ファイルの場所をまとめています。

## 現在のバージョン

| ツール | バージョン | 最終更新日 |
|--------|-----------|-----------|
| Gradle | 9.5.0 | 2026-12-17 |
| Android Gradle Plugin (AGP) | 9.3.1 | 2026-12-17 |
| Kotlin | 2.4.20 | 2026-12-17 |
| Java（ソース・JVM ターゲット） | 17 | - |

バージョンを上げたら、この表と README の「ネイティブ（ビルド環境）」の表も直す。

## 設定ファイルの場所

### Gradle バージョン

**ファイル**: `android/gradle/wrapper/gradle-wrapper.properties`

```properties
distributionUrl=https\://services.gradle.org/distributions/gradle-9.5.0-all.zip
```

### AGP / Kotlin バージョン

**ファイル**: `android/settings.gradle`

```gradle
plugins {
    id "dev.flutter.flutter-plugin-loader" version "1.0.0"
    id "com.android.application" version "9.3.1" apply false
    id "org.jetbrains.kotlin.android" version "2.4.20" apply false
}
```

### アプリ固有の設定

**ファイル**: `android/app/build.gradle`

- `namespace`: io.github.haino357.tsundoku
- `applicationId`: io.github.haino357.tsundoku
- `productFlavors`: `dev`（ID の末尾に `.dev` を付ける・アプリ名 Tsundoku Dev）と `prod`
- `targetSdk` / `minSdk` / `ndkVersion`: Flutter の既定値（`flutter.targetSdkVersion` など）。`compileSdk` は、flutter_local_notifications が 37 以上を求めるため、Flutter の既定値と 37 の大きいほうにしている。今の値は README の表を見る
- Java: `sourceCompatibility` / `targetCompatibility` / `jvmTarget` が 17
- リリース版の署名: `android/key.properties` を読み込む（[Android のリリース署名](android-release-signing.md)）

## バージョン互換性

Gradle と AGP、AGP と Kotlin には組み合わせの制約がある。上げる前に、公式の対応表で今の組み合わせを確かめる。

- [Android Gradle Plugin のリリースノート（必要な Gradle のバージョン）](https://developer.android.com/build/releases/gradle-plugin)
- Flutter が求める最低のバージョンは、ビルドのときの警告（下の「よくあるエラー」）で分かる

## アップグレード手順

### 1. Gradle のアップグレード

`android/gradle/wrapper/gradle-wrapper.properties` を編集:

```properties
distributionUrl=https\://services.gradle.org/distributions/gradle-{VERSION}-all.zip
```

### 2. AGP のアップグレード

`android/settings.gradle` の plugins ブロックを編集:

```gradle
id "com.android.application" version "{VERSION}" apply false
```

### 3. クリーンビルド

```bash
make clean        # fvm flutter clean と fvm flutter pub get
make build-apk    # ビルドが通るか確かめる
```

## トラブルシューティング

### よくあるエラー

#### 「Gradle version will soon be dropped」

Flutter が要求する最低 Gradle バージョンを満たしていない場合に発生。`gradle-wrapper.properties` の `distributionUrl` を更新してください。

#### 「AGP version is lower than Flutter's minimum」

Flutter が要求する最低 AGP バージョンを満たしていない場合に発生。`settings.gradle` の AGP バージョンを更新してください。

### 参考リンク

- [Gradle Releases](https://gradle.org/releases/)
- [Android Gradle Plugin Releases](https://developer.android.com/build/releases/gradle-plugin)
- [Kotlin Releases](https://kotlinlang.org/docs/releases.html)
- [Flutter Android Setup](https://docs.flutter.dev/get-started/install/macos#android-setup)
