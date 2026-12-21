# 開発用コマンド集（`make help` で一覧を表示）

FLUTTER := fvm flutter
DART := fvm dart
# 環境: dev（開発用。初期値）/ prod（本番）。例: make build-ios FLAVOR=prod
FLAVOR := dev
FLAVORS := dev prod
# 使うときに決める（ターゲットごとに FLAVOR を変えられるように）
DART_DEFINES = dart_defines.$(FLAVOR).json
BUILD_ARGS = --flavor $(FLAVOR) --dart-define-from-file=$(DART_DEFINES)

.DEFAULT_GOAL := help

.PHONY: help setup get analyze format test gen check run run-release \
	build-ipa build-ios build-apk build-aab install-ios after-merge update-develop clean check-defines \
	check-android-signing

help: ## コマンド一覧を表示
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2}'

setup: ## 初回セットアップ（FVMのFlutter取得・依存パッケージ取得・dart_defines.{dev,prod}.json作成）
	fvm install
	$(FLUTTER) pub get
	@for flavor in $(FLAVORS); do \
		file=dart_defines.$$flavor.json; \
		if [ -f $$file ]; then \
			continue; \
		elif [ -f dart_defines.json ]; then \
			cp dart_defines.json $$file; \
			echo "$$file を、前の dart_defines.json から作成しました"; \
		else \
			cp dart_defines.example.json $$file; \
			echo "$$file を作成しました。GOOGLE_BOOKS_API_KEY にAPIキーを書いてください"; \
		fi; \
	done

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

run: check-defines ## デバッグ実行（初期値は開発用。端末指定: make run DEVICE=<デバイスID>）
	$(FLUTTER) run $(BUILD_ARGS) $(if $(DEVICE),-d $(DEVICE))

run-release: check-defines ## リリースモードで実行（端末指定: make run-release DEVICE=<デバイスID>）
	$(FLUTTER) run --release $(BUILD_ARGS) $(if $(DEVICE),-d $(DEVICE))

# ストアに出すビルドは、いつも本番にする
build-ipa build-aab: FLAVOR := prod

build-ipa: check-defines ## iOS の配布用ビルド（.ipa。いつも本番）
	$(FLUTTER) build ipa $(BUILD_ARGS)

build-ios: check-defines ## iOS のビルド（.app。初期値は開発用。本番: make build-ios FLAVOR=prod）
	$(FLUTTER) build ios $(BUILD_ARGS)

build-apk: check-defines ## Android の .apk ビルド（初期値は開発用。本番: make build-apk FLAVOR=prod）
	$(FLUTTER) build apk $(BUILD_ARGS)

build-aab: check-defines check-android-signing ## Android の配布用ビルド（.aab。いつも本番。リリース用の鍵で署名する）
	$(FLUTTER) build appbundle $(BUILD_ARGS)

install-ios after-merge: FLAVOR := prod

install-ios: check-defines ## iPhone に本番のリリース版を上書きで入れる（データは残す。端末指定: make install-ios DEVICE=<デバイスID>）
	scripts/after_merge.sh install

after-merge: check-defines ## PR のマージ後: develop を最新にし、マージ済みのブランチを消し、iPhone に本番のリリース版を入れる
	scripts/after_merge.sh

update-develop: ## PR のマージ後: develop を最新にし、マージ済みのブランチを消すだけ（iPhone には入れない）
	scripts/after_merge.sh update

clean: ## ビルド成果物を削除して依存パッケージを取り直す
	$(FLUTTER) clean
	$(FLUTTER) pub get

# FLAVOR の書き間違いと、dart_defines.<環境>.json がないままの実行・ビルドを止める
check-defines:
	@if [ -z "$(filter $(FLAVOR),$(FLAVORS))" ]; then \
		echo 'FLAVOR は dev か prod にしてください（今の値: $(FLAVOR)）'; \
		exit 1; \
	fi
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
