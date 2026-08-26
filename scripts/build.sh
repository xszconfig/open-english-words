#!/usr/bin/env bash
# 一键构建与自验证：analyze + test + debug APK + release APK
# 用法: bash scripts/build.sh
#
# 注意：APK 构建在「临时干净目录」中进行。原因：本仓库目录名含特殊字符（\x08），
# 会被 AGP 写入增量状态 XML（XML 1.0 不允许控制字符）导致 release 构建失败。
# 因此构建时把 app/ 同步到 $TMPDIR 干净路径，产物拷回仓库。
set -euo pipefail
source "$(dirname "$0")/env.sh"   # ORIG_HOME 为真实用户目录

cd "$ROOT/app"
echo "===== 1/4 flutter pub get ====="
flutter pub get

echo "===== 2/4 flutter analyze ====="
flutter analyze

echo "===== 3/4 flutter test ====="
flutter test

echo "===== 4/4 build APK（干净目录）====="
# 若用户 shell 里有 ZHIPU_API_KEY，编译期注入（key 只进 APK，不进代码/git）
DEFINE_ARGS=""
if [ -z "${ZHIPU_API_KEY:-}" ] && [ -f "$ORIG_HOME/.zshrc" ]; then
  eval "$(grep '^export ZHIPU_API_KEY=' "$ORIG_HOME/.zshrc" 2>/dev/null | head -1)"
fi
if [ -n "${ZHIPU_API_KEY:-}" ]; then
  DEFINE_ARGS="--dart-define=ZHIPU_API_KEY=$ZHIPU_API_KEY"
  echo "(已注入 ZHIPU_API_KEY)"
else
  echo "(未找到 ZHIPU_API_KEY，App 将默认走 Mock 模式)"
fi

BUILDDIR="${TMPDIR:-/tmp}/oew_build"
rm -rf "$BUILDDIR" && mkdir -p "$BUILDDIR"
rsync -a --exclude build --exclude .dart_tool --exclude android/.gradle-tmp "$ROOT/app/" "$BUILDDIR/"
mkdir -p "$BUILDDIR/android/.gradle-tmp"
cd "$BUILDDIR"
flutter pub get > /dev/null 2>&1
# shellcheck disable=SC2086
flutter build apk --debug $DEFINE_ARGS
flutter build apk --release --target-platform android-arm64 $DEFINE_ARGS

# 产物拷回仓库
mkdir -p "$ROOT/app/build/app/outputs/flutter-apk"
cp -f build/app/outputs/flutter-apk/app-release.apk "$ROOT/app/build/app/outputs/flutter-apk/" 2>/dev/null || true
cp -f build/app/outputs/flutter-apk/app-debug.apk "$ROOT/app/build/app/outputs/flutter-apk/" 2>/dev/null || true

echo "===== DONE ====="
echo "APK（release/arm64，推荐装机）: $ROOT/app/build/app/outputs/flutter-apk/app-release.apk"
echo "APK（debug/全架构，开发用）: $ROOT/app/build/app/outputs/flutter-apk/app-debug.apk"
echo "安装到手机: adb install -r $ROOT/app/build/app/outputs/flutter-apk/app-release.apk"
