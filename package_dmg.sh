#!/bin/zsh
set -euo pipefail
TASK_DIR="${0:A:h}"
APP="$TASK_DIR/build/NekoCursor.app"

bash "$TASK_DIR/scripts/build-app.sh"

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")
DMG_NAME="NekoCursor-v${VERSION}-macOS-universal.dmg"
mkdir -p "$TASK_DIR/dist"
DMG_PATH="$TASK_DIR/dist/$DMG_NAME"
STAGE_DIR=$(mktemp -d -t catcursor-dmg)
trap 'rm -rf "$STAGE_DIR"' EXIT

ditto "$APP" "$STAGE_DIR/NekoCursor.app"
ln -s /Applications "$STAGE_DIR/Applications"

rm -f "$DMG_PATH"
hdiutil create \
  -volname "NekoCursor v${VERSION}" \
  -srcfolder "$STAGE_DIR" \
  -ov \
  -format UDZO \
  -imagekey zlib-level=9 \
  "$DMG_PATH"

# Verify DMG integrity & codesign inside mounted image
MOUNT_DIR=$(mktemp -d -t catcursor-verify)
hdiutil attach "$DMG_PATH" -nobrowse -readonly -mountpoint "$MOUNT_DIR" >/dev/null
codesign --verify --deep --strict "$MOUNT_DIR/NekoCursor.app"
hdiutil detach "$MOUNT_DIR" >/dev/null
rmdir "$MOUNT_DIR"

(cd "$TASK_DIR/dist" && shasum -a 256 "$DMG_NAME" > "${DMG_NAME}.sha256")
printf '已生成并校验 DMG 安装包：%s\n' "$DMG_PATH"
