#!/bin/zsh
set -euo pipefail
TASK_DIR="${0:A:h}"
APP="$TASK_DIR/build/CatCursor.app"

if [ ! -d "$APP" ]; then
  bash "$TASK_DIR/scripts/build-app.sh"
fi

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")
DMG_NAME="CatCursor-v${VERSION}-macOS-universal.dmg"
DMG_PATH="$TASK_DIR/$DMG_NAME"
STAGE_DIR=$(mktemp -d -t catcursor-dmg)
trap 'rm -rf "$STAGE_DIR"' EXIT

ditto "$APP" "$STAGE_DIR/CatCursor.app"
ln -s /Applications "$STAGE_DIR/Applications"

rm -f "$DMG_PATH"
hdiutil create \
  -volname "CatCursor v${VERSION}" \
  -srcfolder "$STAGE_DIR" \
  -ov \
  -format UDZO \
  -imagekey zlib-level=9 \
  "$DMG_PATH"

# Verify DMG integrity & codesign inside mounted image
MOUNT_DIR=$(mktemp -d -t catcursor-verify)
hdiutil attach "$DMG_PATH" -nobrowse -readonly -mountpoint "$MOUNT_DIR" >/dev/null
codesign --verify --deep --strict "$MOUNT_DIR/CatCursor.app"
hdiutil detach "$MOUNT_DIR" >/dev/null
rmdir "$MOUNT_DIR"

shasum -a 256 "$DMG_PATH" > "$TASK_DIR/SHA256SUMS.txt"
printf '已生成并校验 DMG 安装包：%s\n' "$DMG_PATH"
