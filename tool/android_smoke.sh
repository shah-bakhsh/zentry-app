#!/usr/bin/env bash
set -eu
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am start -W -n tech.shahbakhsh.zentry/.MainActivity
for attempt in $(seq 1 25); do
  adb shell uiautomator dump /sdcard/zentry-ui.xml >/dev/null || continue
  if adb shell cat /sdcard/zentry-ui.xml | grep -q 'Create your account'; then
    echo 'Zentry opened on Android and rendered the welcome screen.'
    exit 0
  fi
  sleep 1
done
exit 1
