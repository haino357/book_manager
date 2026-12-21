# 開発用コマンド集（`make help` で一覧を表示）

FLUTTER := fvm flutter
DART := fvm dart
DART_DEFINES := dart_defines.json
DEFINE_ARGS := --dart-define-from-file=$(DART_DEFINES)

.DEFAULT_GOAL := help

.PHONY: help setup get analyze format test gen check run run-release \
	build-ipa build-ios build-apk build-aab install-ios after-merge update-develop clean check-defines \
	check-android-signing

help: ## コマンド一覧を表示
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2}'

setup: ## 初回セットアップ（FVMのFlutter取得・依存パッケージ取得・dart_defines.json作成）
	fvm install
	$(FLUTTER) pub get
	@if [ ! -f $(DART_DEFINES) ]; then \
		cp dart_defines.example.json $(DART_DEFINES); \
		echo '$(DART_DEFINES) を作成しました。GOOGLE_BOOKS_API_KEY にAPIキーを書いてください'; \
	fi

get: ## 依存パッケージ取得
	$(FLUTTER) pub get

analyze: ## 静的解析
	$(FLUTTER) analyze

format: ## コード整形
	$(DART) format lib test

test: ## 全テスト実行（個別: make test TARGET=test/xxx_test.dart）
	$(FLUTTER) test $(TARGET)

gen: ## コード生成（build_runner）
	$(DART) run build_runner build --delete-conflicting-outputs

check: analyze test ## 静的解析とテストをまとめて実行

run: check-defines ## デバッグ実行（端末指定: make run DEVICE=<デバイスID>）
	$(FLUTTER) run $(DEFINE_ARGS) $(if $(DEVICE),-d $(DEVICE))

run-release: check-defines ## リリースモードで実行（端末指定: make run-release DEVICE=<デバイスID>）
	$(FLUTTER) run --release $(DEFINE_ARGS) $(if $(DEVICE),-d $(DEVICE))

build-ipa: check-defines ## iOS の配布用ビルド（.ipa）
	$(FLUTTER) build ipa $(DEFINE_ARGS)

build-ios: check-defines ## iOS のビルド（.app）
	$(FLUTTER) build ios $(DEFINE_ARGS)

build-apk: check-defines ## Android の .apk ビルド
	$(FLUTTER) build apk $(DEFINE_ARGS)

build-aab: check-defines check-android-signing ## Android の配布用ビルド（.aab。リリース用の鍵で署名する）
	$(FLUTTER) build appbundle $(DEFINE_ARGS)

install-ios: check-defines ## iPhone にリリース版を上書きで入れる（データは残す。端末指定: make install-ios DEVICE=<デバイスID>）
	scripts/after_merge.sh install

after-merge: check-defines ## PR のマージ後: develop を最新にし、マージ済みのブランチを消し、iPhone にリリース版を入れる
	scripts/after_merge.sh

update-develop: ## PR のマージ後: develop を最新にし、マージ済みのブランチを消すだけ（iPhone には入れない）
	scripts/after_merge.sh update

clean: ## ビルド成果物を削除して依存パッケージを取り直す
	$(FLUTTER) clean
	$(FLUTTER) pub get

# dart_defines.json がないまま実行・ビルドしないようにする
check-defines:
	@if [ ! -f $(DART_DEFINES) ]; then \
		echo '$(DART_DEFINES) がありません。make setup を実行してAPIキーを設定してください'; \
		exit 1; \
	fi

# ストアに出す .aab を、デバッグ用の鍵で署名しないようにする
# （鍵の設定は android/key.properties か、環境変数 ANDROID_KEY_PROPERTIES のファイル）
check-android-signing:
	@if [ -z "$$ANDROID_KEY_PROPERTIES" ] && [ ! -f android/key.properties ]; then \
		echo 'リリース用の鍵の設定（android/key.properties）がありません。docs/android-release-signing.md を見て作ってください'; \
		exit 1; \
	fi
