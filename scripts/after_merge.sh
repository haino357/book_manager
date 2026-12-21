#!/usr/bin/env bash
# PR をマージしたあとの作業をまとめて行う
#
#   scripts/after_merge.sh             develop を最新にし、マージ済みのブランチを消し、iPhone に本番（prod）のリリース版を入れる
#   scripts/after_merge.sh install     iPhone に本番（prod）のリリース版を入れるだけ
#   scripts/after_merge.sh update      develop を最新にし、マージ済みのブランチを消すだけ（iPhone には入れない）
#
# iPhone は、つながっている実機を自動で選ぶ（2台以上なら DEVICE=<デバイスID> で指定する）。
# `flutter install` はアプリのデータを消すので使わず、devicectl で上書きして入れる。
set -euo pipefail

cd "$(dirname "$0")/.."

APP=build/ios/iphoneos/Runner.app
# 本番（prod）のアプリの ID。開発用（dev）のビルドを間違えて入れないために確かめる
PROD_BUNDLE_ID=io.github.haino357.tsundoku
DB_PATH=Documents/book_manager.db

step() { printf '\n\033[36m==> %s\033[0m\n' "$1"; }
fail() { printf '\033[31m%s\033[0m\n' "$1" >&2; exit 1; }

# --- develop を最新にし、マージ済みのローカルブランチを消す -----------------------
update_develop() {
  if [ -n "$(git status --porcelain)" ]; then
    fail 'コミットしていない変更があります。コミットするか片付けてから実行してください'
  fi

  local branch
  branch=$(git branch --show-current)
  if [ "$branch" != develop ]; then
    step "今のブランチ（${branch}）の PR がマージ済みか確認"
    local state
    state=$(gh pr view "$branch" --json state -q .state 2>/dev/null || true)
    if [ "$state" != MERGED ]; then
      fail "${branch} の PR はマージされていません（${state:-PR なし}）"
    fi
    echo 'マージ済み'
  fi

  step 'develop に切り替えて最新を取り込む'
  git checkout -q develop
  git fetch -q --prune origin
  git merge --ff-only origin/develop
  git log --oneline -1

  step 'マージ済みのローカルブランチを消す'
  local merged
  merged=$(git branch --merged origin/develop | grep -vE '^\*|^\s*(develop|main|master)$' || true)
  if [ -z "$merged" ]; then
    echo '消すブランチはありません'
  else
    echo "$merged" | xargs git branch -d
  fi
}

# --- iPhone に本番（prod）のリリース版を入れる --------------------------------------------------
find_device() {
  if [ -n "${DEVICE:-}" ]; then
    echo "$DEVICE"
    return
  fi
  local json
  json=$(mktemp)
  xcrun devicectl list devices --json-output "$json" >/dev/null 2>&1 || true
  python3 - "$json" <<'PY'
import json, sys
devices = json.load(open(sys.argv[1]))['result']['devices']
found = [
    d for d in devices
    if d['hardwareProperties'].get('reality') == 'physical'
    and d['hardwareProperties'].get('deviceType') == 'iPhone'
    and d['connectionProperties'].get('tunnelState') == 'connected'
]
if len(found) != 1:
    names = ', '.join(d['deviceProperties'].get('name', '?') for d in found) or 'なし'
    sys.exit(f'つながっている iPhone が1台ではありません（{names}）。DEVICE=<デバイスID> で指定してください')
print(found[0]['hardwareProperties']['udid'])
PY
  rm -f "$json"
}

# アプリのデータベースの大きさと更新日時（アプリが無ければ空）
db_info() {
  xcrun devicectl device info files --device "$1" --domain-type appDataContainer \
    --domain-identifier "$2" 2>/dev/null | grep "$DB_PATH" | awk '{print $(NF-3), $(NF-2), $(NF-1), $NF}' || true
}

install_ios() {
  step 'iPhone を探す'
  local device
  device=$(find_device)
  xcrun devicectl list devices 2>/dev/null | grep "$device" || true

  step '本番のリリース版をビルド（API キー入り）'
  make build-ios FLAVOR=prod

  step 'ビルドしたアプリを確認'
  local plist="$APP/Info.plist"
  local bundle
  bundle=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$plist")
  echo "表示名: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleDisplayName' "${plist}")"
  echo "ID: $bundle"
  [ "$bundle" = "$PROD_BUNDLE_ID" ] || fail "本番のアプリではありません（${PROD_BUNDLE_ID} のはず）"
  echo "バージョン: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "${plist}") ($(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "${plist}"))"
  /usr/libexec/PlistBuddy -c 'Print :NSCameraUsageDescription' "$plist" >/dev/null 2>&1 \
    || fail 'カメラの使用目的（NSCameraUsageDescription）がありません'
  echo 'カメラの使用目的: あり'
  [ -d "${APP}/PlugIns/ReadingWidgetExtension.appex" ] || fail 'ホーム画面のウィジェットが入っていません'
  echo 'ウィジェット: あり'
  # キーの値は表示しない
  grep -qaE 'AIza[0-9A-Za-z_-]{35}' "$APP/Frameworks/App.framework/App" \
    || fail 'API キーが入っていません（dart_defines.prod.json を確認してください）'
  echo 'API キー: 入っている'

  step 'iPhone のデータ（入れる前）'
  local before
  before=$(db_info "$device" "$bundle")
  echo "${before:-（アプリが入っていない、またはデータなし）}"

  step 'iPhone に入れる（データはそのまま）'
  xcrun devicectl device install app --device "$device" "$APP" 2>&1 | grep -E 'App installed|bundleID|rror' || true

  step 'iPhone のデータ（入れた後）'
  local after
  after=$(db_info "$device" "$bundle")
  echo "${after:-（データなし）}"
  if [ -n "$before" ] && [ "$before" != "$after" ]; then
    fail 'データベースの大きさ・更新日時が入れる前と変わりました。アプリを開いて確認してください'
  fi

  step '完了'
}

case "${1:-all}" in
  all)
    update_develop
    install_ios
    ;;
  install)
    install_ios
    ;;
  update)
    update_develop
    step '完了'
    ;;
  *)
    fail "使い方: $0 [install|update]"
    ;;
esac
