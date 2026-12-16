#!/usr/bin/env sh
# 7FA4 插件包：自动下载 + 安装（Linux / macOS）
# 用法：sh install-extensions.sh
#   可选环境变量：
#     CODE=/path/to/code      指定 VS Code 命令（默认 code）
#     BASE_URL=http://...     指定下载源（默认自动探测）

set -e
cd "$(dirname "$0")"

CODE="${CODE:-code}"
if ! command -v "$CODE" >/dev/null 2>&1; then
  echo "[错误] 找不到 $CODE 命令。"
  echo "       先安装 VS Code，或指定路径：CODE=/usr/share/code/bin/code sh install-extensions.sh"
  exit 1
fi
echo "[ok] VS Code: $(command -v "$CODE")"

# ---- 下载工具 ----
if command -v curl >/dev/null 2>&1; then
  DL() { curl -fLk --retry 2 --max-time 300 -o "$2" "$1"; }
  PROBE() { curl -fsk --max-time 8 -o /dev/null "$1"; }
elif command -v wget >/dev/null 2>&1; then
  DL() { wget -q --no-check-certificate -T 300 -O "$2" "$1"; }
  PROBE() { wget -q --no-check-certificate -T 8 --spider "$1"; }
else
  echo "[错误] 需要 curl 或 wget"
  exit 1
fi

# ---- 选择下载源 ----
BASE="${BASE_URL:-}"
if [ -z "$BASE" ]; then
  for u in http://127.0.0.1:9080 https://jx.7fa4.cn:5308; do
    if PROBE "$u/plugins/install-extensions.sh"; then BASE="$u"; break; fi
  done
fi
if [ -z "$BASE" ]; then
  echo "[错误] 没有可达的下载源。先启动 loader，或手动指定："
  echo "       BASE_URL=http://127.0.0.1:9080 sh install-extensions.sh"
  exit 1
fi
echo "[ok] 下载源: $BASE"
echo

# ---- 下载 ----
FAILED=""
for f in \
  /VSCode-7fa4.vsix \
  /plugins/cph-ng-0.7.10.vsix \
  /plugins/cph-ng-0.7.10-vsc1.57.vsix \
  /plugins/cpptools-linux.vsix \
  /plugins/ms-ceintl.vscode-language-pack-zh-hans-1.54.2.vsix \
  /Asterveil-0.2.4-chrome.zip \
  /Asterveil-Pro-0.2.4-chrome.zip \
  /Asterveil-0.2.4-firefox.zip \
  /Asterveil-Pro-0.2.4-firefox.zip \
  /plugins/Competitive-Companion.zip
do
  name=$(basename "$f")
  if [ -e "$name" ]; then
    echo "[skip] $name"
    continue
  fi
  echo "[get ] $name"
  if ! DL "$BASE$f" "$name"; then
    echo "  [失败] $name"
    rm -f "$name"
    FAILED="$FAILED $name"
  fi
done
echo

# ---- 按平台/版本挑 CPH NG ----
CPH="cph-ng-0.7.10.vsix"
CPH_ALT="cph-ng-0.7.10-vsc1.57.vsix"
ver=$("$CODE" --version 2>/dev/null | head -1 || true)
major=$(echo "$ver" | cut -d. -f1)
minor=$(echo "$ver" | cut -d. -f2)
case "$major" in ''|*[!0-9]*) major=0 ;; esac
case "$minor" in ''|*[!0-9]*) minor=0 ;; esac
# 1.57.x 及以下用兼容构建（engines ^1.57.0）；版本识别不出来也走兼容版
if [ "$major" -lt 1 ] || { [ "$major" -eq 1 ] && [ "$minor" -lt 97 ]; }; then
  CPH="$CPH_ALT"
fi
echo "[info] VS Code ${ver:-未知} -> $CPH"
echo

# ---- 安装（已装过的一律跳过，避免降级）----
installed=$("$CODE" --list-extensions 2>/dev/null | tr 'A-Z' 'a-z' || true)
inst() {
  file=$1
  id=$(echo "$2" | tr 'A-Z' 'a-z')
  [ -e "$file" ] || return 0
  if echo "$installed" | grep -qx "$id"; then
    echo "[skip] $2 已安装，跳过（不降级）"
    return 0
  fi
  echo "[inst] $file"
  if ! "$CODE" --install-extension "$file" --force; then
    echo "  [警告] $file 安装失败"
    return 1
  fi
  return 0
}

inst VSCode-7fa4.vsix 7fa4.7fa4-oj || true
inst ms-ceintl.vscode-language-pack-zh-hans-1.54.2.vsix ms-ceintl.vscode-language-pack-zh-hans || true
if ! inst "$CPH" langningchen.cph-ng && [ "$CPH" != "$CPH_ALT" ]; then
  echo "[retry] $CPH_ALT（兼容 VS Code 1.57）"
  inst "$CPH_ALT" langningchen.cph-ng || true
fi

# Linux 上顺带装 C/C++（macOS 不装 linux 版）
if [ "$(uname -s)" = "Linux" ]; then
  inst cpptools-linux.vsix ms-vscode.cpptools
fi
echo

echo "==== 完成，重开 VS Code 生效。===="
echo
echo "已下载但未自动安装："
echo "  cpptools-linux.vsix        仅 Linux 机器需要"
echo "  Asterveil-*-chrome.zip     解压 -> chrome://extensions -> 开发者模式 -> 加载已解压的扩展程序"
echo "  Asterveil-*-firefox.zip    解压 -> about:debugging#/runtime/this-firefox -> 临时载入附加组件 -> manifest.json（NOI Linux）"
echo "  Competitive-Companion.zip  同上"
[ -n "$FAILED" ] && echo "[提示] 下载失败:$FAILED"
echo "文件保存在：$(pwd)"
