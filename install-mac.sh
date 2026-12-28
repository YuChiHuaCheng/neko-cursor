#!/usr/bin/env bash
set -euo pipefail

REPO="YuChiHuaCheng/neko-cursor"
VERSION="${CATCURSOR_VERSION:-1.3.0}"
DMG_NAME="NekoCursor-v${VERSION}-macOS-universal.dmg"
DOWNLOAD_URL="https://github.com/${REPO}/releases/download/v${VERSION}/${DMG_NAME}"
APP_BUNDLE="NekoCursor.app"
DEST_APP="/Applications/${APP_BUNDLE}"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "❌ 此脚本仅适用于 macOS。Windows 用户请直接下载 Release 中的 NekoCursor-v${VERSION}-Windows-x64.exe。" >&2
  exit 1
fi

TMP_DIR="$(mktemp -d -t nekocursor-install)"
MOUNT_DIR="${TMP_DIR}/mount"
DMG_FILE="${TMP_DIR}/${DMG_NAME}"
mkdir -p "$MOUNT_DIR"

cleanup() {
  if mount | grep -q "$MOUNT_DIR"; then
    hdiutil detach "$MOUNT_DIR" >/dev/null 2>&1 || true
  fi
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

echo "🐱 正在从 GitHub Release 下载 NekoCursor v${VERSION}..."
curl -fSL --progress-bar "$DOWNLOAD_URL" -o "$DMG_FILE"

echo "📦 正在挂载安装包并校验应用签名完整性..."
hdiutil attach "$DMG_FILE" -nobrowse -readonly -mountpoint "$MOUNT_DIR" >/dev/null
codesign --verify --deep --strict "${MOUNT_DIR}/${APP_BUNDLE}"

if pgrep -f "(CatCursor|NekoCursor)\.app/Contents/MacOS/CatCursor" >/dev/null 2>&1; then
  echo "🔄 检测到正在运行的旧版本，正在平滑关闭..."
  pkill -f "(CatCursor|NekoCursor)\.app/Contents/MacOS/CatCursor" || true
  sleep 0.5
fi

echo "🚀 正在安装到 ${DEST_APP}..."
rm -rf "$DEST_APP"
ditto "${MOUNT_DIR}/${APP_BUNDLE}" "$DEST_APP"

echo "✨ 安装完成！正在启动 NekoCursor..."
open "$DEST_APP"

echo ""
echo "💡 提示："
echo "   - 随时按 ⌘⌥P 可暂停/恢复小猫光标，点顶部菜单栏小猫图标可切毛色、调体型/脸型/毛长/性格或开关隐藏系统箭头。"
echo "   - 如需用 AI 发自家猫咪照片定制专属毛色，可下载仓库后运行 bash install-skill.sh 安装配套 Skill。"
