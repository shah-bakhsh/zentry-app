#!/usr/bin/env bash
set -eu
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am start -W -n tech.shahbakhsh.zentry/.MainActivity
python3 tool/check_android_ui.py
