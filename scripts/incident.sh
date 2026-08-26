#!/usr/bin/env bash
# 事故库检索：改动/排查前先查有没有踩过类似的坑。
# 用法: bash scripts/incident.sh <关键词> [关键词2 ...]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

if [ $# -eq 0 ]; then
  echo "事故库清单（docs/incidents/）："
  ls "$ROOT/docs/incidents/" 2>/dev/null | sed 's/^/  /'
  echo
  echo "用法: bash scripts/incident.sh <关键词>"
  exit 0
fi

echo "=== 事故库检索：$* ==="
grep -rn -iE "$(printf '%s|' "$@" | sed 's/|$//')" "$ROOT/docs/incidents/" 2>/dev/null \
  | head -40 || echo "（无匹配）"
