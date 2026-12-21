# Android のリリース署名

Google Play に出す App Bundle（.aab）は、自分で作った「アップロード鍵」で署名する。Google Play では Play App Signing を使い、利用者に届くアプリには Google が持つ「アプリ署名鍵」で署名し直してもらう。

## しくみ

- `android/app/build.gradle` が、リリース版をビルドするときに `android/key.properties` を読み込む
  - 環境変数 `ANDROID_KEY_PROPERTIES` に、ほかの場所のファイルを指定することもできる
- `key.properties` が無いときは、デバッグ用の鍵で署名する（`flutter run --release` などを鍵なしで試せるようにするため）
- ストアに出す `.aab` は `make build-aab` で作る。鍵の設定が無いと、ビルドする前に止まる
- `key.properties`・`*.jks`・`*.keystore` は `android/.gitignore` で除外していて、Git には入らない

## 初めて鍵を作る

1. アップロード鍵を作る。置き場所はリポジトリの外にする（例: `~/.android-keys/`）

   ```bash
   mkdir -p ~/.android-keys
   keytool -genkey -v \
     -keystore ~/.android-keys/tsundoku-upload.jks \
     -keyalg RSA -keysize 2048 -validity 10000 \
     -alias upload
   ```

   - パスワードと、名前などの質問に答える。名前などはストアには表示されない
   - 鍵ストアの形式は PKCS12（今の `keytool` の既定）になり、鍵のパスワードは鍵ストアのパスワードと同じになる
   - `keytool` が見つからないときは、Android Studio に入っている JDK のものを使う（`/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool`）

2. `android/key.properties` を作る（Git には入らない）

   ```properties
   storeFile=/Users/<ユーザー名>/.android-keys/tsundoku-upload.jks
   storePassword=<鍵ストアのパスワード>
   keyAlias=upload
   keyPassword=<鍵のパスワード（PKCS12 なら鍵ストアのパスワードと同じ）>
   ```

   - `storeFile` には絶対パス、`~/` から始まるパス、`key.properties` のあるフォルダ（`android/`）から見た相対パスのどれかを書ける

3. 配布用にビルドする

   ```bash
   make build-aab
   ```

   `build/app/outputs/bundle/prodRelease/app-prod-release.aab` ができる。

4. 署名を確かめる（任意）

   ```bash
   keytool -printcert -jarfile build/app/outputs/bundle/prodRelease/app-prod-release.aab
   ```

   `keytool -genkey` で答えた名前が出れば、アップロード鍵で署名できている。`.apk` は `keytool` では読めないので、`~/Library/Android/sdk/build-tools/<バージョン>/apksigner verify --print-certs <apk>` で確かめる（鍵の設定が無いときは `CN=Android Debug` になる）。

## 鍵の保管

- **鍵のファイル（.jks）とパスワードは、パソコンとは別の場所にも残しておく**（パスワード管理アプリなど）
- Play App Signing を使っていれば、アップロード鍵を無くしても、Play Console から新しいアップロード鍵への切り替えを申請できる。ただし手続きに時間がかかるので、無くさないようにする
- 鍵のファイルやパスワードを、Issue・PR・チャットなどに貼らない

## Play Console での設定

- 初めてアプリを作るときに Play App Signing を有効にする（新しいアプリでは既定で有効）
- 最初の `.aab` をアップロードすると、その署名がアップロード鍵として登録される
