#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_SRC="${SCRIPT_DIR}/skills/cat-cursor-customizer"
SKILL_NAME="cat-cursor-customizer"

if [ ! -f "${SKILL_SRC}/SKILL.md" ]; then
  echo "❌ 未找到 ${SKILL_SRC}/SKILL.md，请在项目根目录运行。"
  exit 1
fi

install_to() {
  local target_base="$1"
  local label="$2"
  mkdir -p "${target_base}"
  local dest="${target_base}/${SKILL_NAME}"
  if [ -L "${dest}" ] || [ -e "${dest}" ]; then
    rm -rf "${dest}"
  fi
  ln -s "${SKILL_SRC}" "${dest}"
  echo "✅ 已安装到 ${label}: ${dest}"
}

echo "🐱 开始安装 CatCursor 配套专属猫咪定制 Skill (cat-cursor-customizer)..."
INSTALLED=0

if [ -d "${HOME}/.claude" ]; then
  install_to "${HOME}/.claude/skills" "Claude Code"
  INSTALLED=$((INSTALLED + 1))
fi

if [ -d "${HOME}/.codex" ]; then
  install_to "${HOME}/.codex/skills" "Codex"
  INSTALLED=$((INSTALLED + 1))
fi

if [ -d "${HOME}/.gemini/config" ]; then
  install_to "${HOME}/.gemini/config/skills" "Antigravity / Gemini"
  INSTALLED=$((INSTALLED + 1))
fi

if [ -d "${HOME}/.agents" ] || [ "${INSTALLED}" -eq 0 ]; then
  install_to "${HOME}/.agents/skills" "通用 Agent Skills (~/.agents/skills)"
  INSTALLED=$((INSTALLED + 1))
fi

echo ""
echo "🎉 安装完成！下一步只需打开你的 AI 助手，发一张你家小猫咪的照片并说："
echo "   \"帮我把这张照片里的小猫咪变成我的 CatCursor 鼠标光标\""
