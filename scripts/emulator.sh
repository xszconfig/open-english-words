#!/usr/bin/env bash
# 一键启动 Android 12 (API 31) 测试模拟器（headless）。
# 用法: bash scripts/emulator.sh [start|stop|status]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

export ANDROID_AVD_HOME="$ROOT/toolchain/avd"
export ANDROID_SDK_ROOT="$ROOT/toolchain/android-sdk"
export HOME="$ROOT/toolchain/home"
EMU="/Users/$(id -un)/Library/Android/sdk/emulator/emulator"
IMGDIR="$ROOT/toolchain/android-sdk/system-images/android-31/google_apis/arm64-v8a"
ADB="/Users/$(id -un)/Library/Android/sdk/platform-tools/adb"

case "${1:-start}" in
  start)
    if "$ADB" devices | grep -q 'emulator-5554.*device'; then
      echo "模拟器已在运行"
    else
      nohup "$EMU" -avd test31 -sysdir "$IMGDIR" -no-window -no-audio \
        -no-boot-anim -no-snapshot -gpu swiftshader_indirect -accel on \
        -memory 2048 > /tmp/emulator.log 2>&1 &
      echo "模拟器启动中（pid $!），等待 boot…"
      "$ADB" wait-for-device
      for i in $(seq 1 36); do
        B=$("$ADB" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
        [ "$B" = "1" ] && break
        sleep 5
      done
      echo "boot_completed=${B:-未完成}"
    fi
    ;;
  stop)
    "$ADB" -s emulator-5554 emu kill 2>/dev/null || true
    echo "已请求关闭"
    ;;
  status)
    "$ADB" devices
    ;;
  *)
    echo "用法: bash scripts/emulator.sh [start|stop|status]"
    ;;
esac
