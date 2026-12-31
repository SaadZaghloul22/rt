#!/bin/bash
# Installs a release APK on the running emulator, launches it, waits, and fails if it crashed.
# Usage: smoke.sh <apk> <package> <outdir>
APK=$1; PKG=$2; OUT=$3
mkdir -p "$OUT"
adb install -r -g "$APK" > "$OUT/install.txt" 2>&1 || { cat "$OUT/install.txt"; echo "alive=install-failed" > "$OUT/status.txt"; exit 1; }
# The emulator's own launcher sometimes stops responding; its dialog would cover the app and swallow taps.
adb shell settings put global hide_error_dialogs 1
for try in 1 2 3; do
  adb logcat -c
  adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  for t in 5 15 30 45; do
    sleep $(( t == 5 ? 5 : (t == 15 ? 10 : 15) ))
    adb exec-out screencap -p > "$OUT/screen_${t}s.png" 2>/dev/null
  done
  adb shell pidof "$PKG" > "$OUT/pid.txt" 2>/dev/null
  adb logcat -d > "$OUT/logcat.txt"
  # A fresh emulator updates Google Play services, and Android then closes every app that was using them.
  # That is not the app's fault: launch it again.
  if grep -E "Killing [0-9]+:$PKG/.*depends on provider com.google.android.gms" "$OUT/logcat.txt"; then
    echo "closed by a Play services update, launching again"
  elif ! grep -q "Start proc [0-9]*:$PKG" "$OUT/logcat.txt"; then
    echo "the launch never reached the app (emulator still busy), launching again"
  else
    break
  fi
done
grep -n -A60 "FATAL EXCEPTION" "$OUT/logcat.txt" > "$OUT/crash.txt" || true
grep -n "E/flutter\|F libc\|DEBUG   :\|AndroidRuntime" "$OUT/logcat.txt" | head -200 > "$OUT/errors.txt" || true
if [ -s "$OUT/crash.txt" ] || [ ! -s "$OUT/pid.txt" ]; then
  echo "alive=no" > "$OUT/status.txt"
  echo "===== CRASH ($PKG) ====="; head -80 "$OUT/crash.txt"; head -60 "$OUT/errors.txt"
  exit 1
fi
echo "alive=yes" > "$OUT/status.txt"

# Then use it blindly: 700 random taps, swipes and back presses in one fixed order. Any crash fails the run.
adb logcat -c
adb shell monkey -p "$PKG" -s 7 --throttle 120 --pct-syskeys 0 --pct-appswitch 4 --ignore-security-exceptions -v 700 > "$OUT/monkey.txt" 2>&1
sleep 3
adb exec-out screencap -p > "$OUT/monkey.png" 2>/dev/null
adb logcat -d > "$OUT/monkey_logcat.txt"
grep -n -A40 "FATAL EXCEPTION" "$OUT/monkey_logcat.txt" | grep -A40 -B2 "$PKG" > "$OUT/monkey_crash.txt" || true
grep -n "E flutter\|E/flutter" "$OUT/monkey_logcat.txt" | head -80 > "$OUT/monkey_flutter.txt" || true
rm -f "$OUT/monkey_logcat.txt"
if [ -s "$OUT/monkey_crash.txt" ] || grep -q "CRASH: $PKG" "$OUT/monkey.txt"; then
  echo "monkey=crash" >> "$OUT/status.txt"; cat "$OUT/monkey_crash.txt"; tail -30 "$OUT/monkey.txt"; exit 1
fi
echo "monkey=ok flutter_errors=$(wc -l < "$OUT/monkey_flutter.txt")" >> "$OUT/status.txt"

# Apps that offer "style text in any app" (ACTION_PROCESS_TEXT): open the sheet the way
# another app would, tap a style, and check the sheet closes without crashing.
COMP=$( { adb shell cmd package query-activities --brief -a android.intent.action.PROCESS_TEXT -t text/plain 2>/dev/null; adb shell dumpsys package "$PKG" 2>/dev/null | grep -A4 "android.intent.action.PROCESS_TEXT:"; } | tr -d '\r' | grep -oE "$PKG/[A-Za-z0-9_.]+" | head -1)
if [ -n "$COMP" ]; then
  echo "process-text activity: $COMP"
  adb logcat -c
  adb shell am start -W -n "$COMP" -a android.intent.action.PROCESS_TEXT -t text/plain --es android.intent.extra.PROCESS_TEXT "محمد" > "$OUT/pt_start.txt" 2>&1
  sleep 10
  adb exec-out screencap -p > "$OUT/pt_sheet.png" 2>/dev/null
  OPEN=$(adb shell dumpsys activity activities | grep -c "ProcessTextActivity")
  SIZE=$(adb shell wm size | tr -d '\r' | grep -oE '[0-9]+x[0-9]+' | tail -1); W=${SIZE%x*}; H=${SIZE#*x}
  adb shell input tap $(( W * 40 / 100 )) $(( H * 62 / 100 ))
  sleep 4
  adb exec-out screencap -p > "$OUT/pt_after.png" 2>/dev/null
  LEFT=$(adb shell dumpsys activity activities | grep -c "ProcessTextActivity")
  adb logcat -d > "$OUT/pt_logcat.txt"
  grep -n -A60 "FATAL EXCEPTION" "$OUT/pt_logcat.txt" > "$OUT/pt_crash.txt" || true
  echo "pt_open=$OPEN pt_left_after_tap=$LEFT size=$SIZE" | tee -a "$OUT/status.txt"
  if [ -s "$OUT/pt_crash.txt" ] || [ "$OPEN" -eq 0 ] || [ "$LEFT" -ne 0 ]; then
    echo "pt=fail" >> "$OUT/status.txt"
    echo "===== PROCESS_TEXT FAILED ====="; cat "$OUT/pt_start.txt"; head -80 "$OUT/pt_crash.txt"; grep -n "E/flutter" "$OUT/pt_logcat.txt" | head -40
    exit 1
  fi
  echo "pt=ok" >> "$OUT/status.txt"
fi
echo "OK: $PKG still running after 45s"; head -30 "$OUT/errors.txt"
