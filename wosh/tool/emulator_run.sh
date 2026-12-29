#!/bin/bash
# Plays one whole round on the emulator with two drawn faces: page server, face reader, warps, smile rule and clip.
mkdir -p screenshots
flutter build apk --debug --dart-define=DEMO=true > screenshots/build.txt 2>&1 || { tail -40 screenshots/build.txt; exit 1; }
adb install -r -g build/app/outputs/flutter-apk/app-debug.apk
adb shell settings put global hide_error_dialogs 1
adb logcat -c
adb shell monkey -p com.stoneface.duel -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
for i in $(seq 1 50); do sleep 6; adb exec-out screencap -p > screenshots/s_$(printf %02d $i).png; adb logcat -d | grep -q "DEMO clip" && break; done
adb logcat -d | grep -E "PAGE |FATAL|chromium" | tail -60 > screenshots/page.txt; cat screenshots/page.txt
grep -q "DEMO loser=0" screenshots/page.txt && echo "round=ok" | tee screenshots/status.txt || { echo "round=fail" | tee screenshots/status.txt; exit 1; }
