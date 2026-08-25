#!/usr/bin/env bash
# 一键构建与自验证：analyze + test + debug APK
# 用法: bash scripts/build.sh
set -euo pipefail
source "$(dirname "$0")/env.sh"   # ORIG_HOME 为真实用户目录

cd "$ROOT/app"
echo "===== 1/4 flutter pub get ====="
flutter pub get

echo "===== 2/4 flutter analyze ====="
flutter analyze

echo "===== 3/4 flutter test ====="
flutter test

echo "===== 4/4 build debug APK ====="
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
# shellcheck disable=SC2086
flutter build apk --debug $DEFINE_ARGS
flutter build apk --release --target-platform android-arm64 $DEFINE_ARGS

APK="$(find build/app/outputs/flutter-apk -maxdepth 1 -name 'app-release.apk' | head -1)"
APK_DEBUG="$(find build/app/outputs/flutter-apk -maxdepth 1 -name 'app-debug.apk' | head -1)"
echo "===== DONE ====="
echo "APK（release/arm64，推荐装机）: $ROOT/app/$APK"
echo "APK（debug/全架构，开发用）: $ROOT/app/$APK_DEBUG"
echo "安装到手机: adb install -r $ROOT/app/$APK"
