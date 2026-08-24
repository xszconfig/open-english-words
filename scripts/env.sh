#!/usr/bin/env bash
# 自包含开发环境脚本：所有工具链都在仓库 toolchain/ 内，不污染系统。
# 用法: source scripts/env.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ORIG_HOME="$HOME"

# ---- 工具链路径 ----
export FLUTTER_ROOT="$ROOT/toolchain/flutter"
# JDK：优先仓库内 toolchain/jdk；否则回退系统 Homebrew OpenJDK
if [ ! -x "$ROOT/toolchain/jdk/bin/java" ] && [ -x /opt/homebrew/opt/openjdk@21/bin/java ]; then
  ln -sfn /opt/homebrew/opt/openjdk@21 "$ROOT/toolchain/jdk"
fi
export JAVA_HOME="$ROOT/toolchain/jdk"
export PATH="$FLUTTER_ROOT/bin:$JAVA_HOME/bin:$PATH"

# ---- 缓存全部收进仓库（控制磁盘占用、避免写系统目录）----
export PUB_CACHE="$ROOT/.pub-cache"
export GRADLE_USER_HOME="$ROOT/.gradle-home"
export HOME="$ROOT/toolchain/home"          # flutter/dart/gradle 的配置写入这里
mkdir -p "$HOME" "$PUB_CACHE" "$GRADLE_USER_HOME"

# ---- Android SDK：优先仓库内 SDK（软链系统组件 + 补充 build-tools 36）----
if [ -d "$ROOT/toolchain/android-sdk/build-tools" ] && [ -z "${ANDROID_HOME:-}" ]; then
  export ANDROID_HOME="$ROOT/toolchain/android-sdk"
  export ANDROID_SDK_ROOT="$ROOT/toolchain/android-sdk"
elif [ -z "${ANDROID_HOME:-}" ] || [ ! -d "$ANDROID_HOME" ]; then
  CAND="$ORIG_HOME/Library/Android/sdk"
  if [ -d "$CAND" ]; then export ANDROID_HOME="$CAND"; export ANDROID_SDK_ROOT="$CAND"; fi
fi
export ANDROID_HOME ANDROID_SDK_ROOT

# ---- 检查 ----
echo "FLUTTER_ROOT=$FLUTTER_ROOT"
echo "JAVA_HOME=$JAVA_HOME"
echo "ANDROID_HOME=${ANDROID_HOME:-未设置}"
flutter --version 2>/dev/null | head -1 || echo "flutter 不可用（先运行 scripts/setup.sh）"

# 部署 Gradle 镜像 init 脚本（绕过被黑洞的 plugins.gradle.org）
mkdir -p "$GRADLE_USER_HOME/init.d"
cp -f "$ROOT/scripts/mirrors.gradle.kts" "$GRADLE_USER_HOME/init.d/" 2>/dev/null || true
