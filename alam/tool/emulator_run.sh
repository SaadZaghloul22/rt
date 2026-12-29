#!/bin/bash
# Installs the release build and turns the daily reminder on from the game, then checks that Android really has it.
mkdir -p screenshots; S=screenshots
flutter build apk --release > $S/build.txt 2>&1 || { tail -40 $S/build.txt; exit 1; }
keytool -genkeypair -keystore t.jks -storepass android -keypass android -alias t -keyalg RSA -keysize 2048 -validity 100 -dname "CN=T" > /dev/null 2>&1
BT=$ANDROID_HOME/build-tools/$(ls $ANDROID_HOME/build-tools | sort -V | tail -1)
$BT/apksigner sign --ks t.jks --ks-pass pass:android --out t.apk build/app/outputs/flutter-apk/app-release.apk
adb install -r -g t.apk; adb shell settings put global hide_error_dialogs 1; adb logcat -c
adb shell monkey -p com.dontdrop.flag -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
tap() { # text to look for
  for i in 1 2 3 4 5 6 7 8 9; do
    adb shell uiautomator dump /sdcard/u.xml > /dev/null 2>&1; adb pull /sdcard/u.xml $S/u.xml > /dev/null 2>&1
    if grep -q "isn&apos;t responding\|isn't responding" $S/u.xml; then W=$(python3 -c "
import re;s=open('screenshots/u.xml',encoding='utf8').read()
n=[n for n in re.findall(r'<node[^>]*>',s) if 'text=\"Wait\"' in n][0];a=list(map(int,re.findall(r'\d+',re.search(r'bounds=\"([^\"]*)\"',n).group(1))));print((a[0]+a[2])//2,(a[1]+a[3])//2)"); adb shell input tap $W; echo "closed the launcher message"; sleep 2; continue; fi   # the emulator's own launcher, not the game
    B=$(python3 - "$1" <<'P'
import re,sys
s=open('screenshots/u.xml',encoding='utf8').read()
for n in re.findall(r'<node[^>]*>',s):
    t=re.search(r'text="([^"]*)"',n).group(1)+re.search(r'content-desc="([^"]*)"',n).group(1)
    if sys.argv[1] in t:
        a=list(map(int,re.findall(r'\d+',re.search(r'bounds="([^"]*)"',n).group(1))));print((a[0]+a[2])//2,(a[1]+a[3])//2);break
P
)
    [ -n "$B" ] && { adb shell input tap $B; echo "tapped $1 at $B"; return 0; }; sleep 4
  done; echo "not found: $1"; return 1; }
sleep 25; adb exec-out screencap -p > $S/1.png
tap "Flag hour"; sleep 3; adb exec-out screencap -p > $S/2.png
tap "Remind me"; sleep 6; adb exec-out screencap -p > $S/3.png
adb shell dumpsys alarm | grep -A3 "com.dontdrop.flag" | head -20 > $S/alarm.txt; cat $S/alarm.txt
adb logcat -d | grep -E "I flutter|E flutter|FATAL|invalid_icon" | tail -20 > $S/log.txt; cat $S/log.txt
if grep -q "com.dontdrop.flag" $S/alarm.txt && ! grep -q "remind:" $S/log.txt; then echo "reminder=ok" | tee $S/status.txt; else echo "reminder=fail" | tee $S/status.txt; exit 1; fi
