#!/usr/bin/env bash
# 把 container/ 脚本同步到 app/assets/container/（Flutter assets 副本）。
# 修改 container/ 下任何脚本后，务必运行本脚本再出包，否则 APK 内脚本是旧的。
set -euo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$REPO/container"
DST="$REPO/app/assets/container"

mkdir -p "$DST/lib"
cp -f "$SRC"/*.sh "$DST/" 2>/dev/null || true
cp -f "$SRC"/lib/*.sh "$DST/lib/" 2>/dev/null || true

echo "已同步 container/ → app/assets/container/"
for f in "$DST"/*.sh "$DST"/lib/*.sh; do
  chmod +x "$f"
done
echo "完成。"
