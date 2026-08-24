#!/usr/bin/env bash
# 下载抠图模型 u2netp.onnx（4.5MB，U²-Netp 显著性抠图）
# 用法: bash scripts/get_model.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$ROOT/assets/models"

ok=0
for u in \
 "https://github.com/danielgatis/rembg/releases/download/v0.0.0/u2netp.onnx" \
 "https://ghproxy.net/https://github.com/danielgatis/rembg/releases/download/v0.0.0/u2netp.onnx" \
 "https://gh-proxy.com/https://github.com/danielgatis/rembg/releases/download/v0.0.0/u2netp.onnx" \
 "https://mirror.ghproxy.com/https://github.com/danielgatis/rembg/releases/download/v0.0.0/u2netp.onnx"; do
  echo "try: $u"
  if curl -fL --retry 2 --max-time 120 -o "$ROOT/assets/models/u2netp.onnx" "$u" 2>/dev/null; then
    sz=$(stat -f%z "$ROOT/assets/models/u2netp.onnx" 2>/dev/null || stat -c%s "$ROOT/assets/models/u2netp.onnx")
    echo "OK size=$sz"
    if [ "$sz" -gt 1000000 ]; then ok=1; break; else rm -f "$ROOT/assets/models/u2netp.onnx"; fi
  fi
done
[ "$ok" = 1 ] || { echo "下载失败"; exit 1; }

# 同步到安卓 assets
mkdir -p "$ROOT/app/android/app/src/main/assets/models"
cp "$ROOT/assets/models/u2netp.onnx" "$ROOT/app/android/app/src/main/assets/models/"
echo "已同步到 app/android/app/src/main/assets/models/u2netp.onnx"
