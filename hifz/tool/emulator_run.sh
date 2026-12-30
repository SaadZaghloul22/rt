#!/bin/bash
# The release build on an emulator: the real download, the real speech engine on a recorded recitation, the microphone and the reminder.
mkdir -p screenshots; S=screenshots; A=com.quranrecall.hifz
flutter build apk --release -t tool/check_main.dart > $S/build.txt 2>&1 || { tail -60 $S/build.txt; echo "build=fail" > $S/status.txt; exit 1; }
BT=$ANDROID_HOME/build-tools/$(ls $ANDROID_HOME/build-tools | sort -V | tail -1)
keytool -genkeypair -keystore t.jks -storepass android -keypass android -alias t -keyalg RSA -keysize 2048 -validity 100 -dname "CN=T" > /dev/null 2>&1
$BT/apksigner sign --ks t.jks --ks-pass pass:android --out t.apk build/app/outputs/flutter-apk/app-release.apk
adb install -r -g t.apk; adb logcat -c
adb shell monkey -p $A -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
for i in $(seq 1 120); do sleep 5; adb logcat -d | grep -q "CHECK end" && break; done
adb logcat -d | grep "CHECK " | sed 's/.*CHECK/CHECK/' | tee $S/log.txt
adb logcat -d | grep -E "FATAL|AndroidRuntime|E flutter|onnx" | tail -40 > $S/errors.txt
adb shell dumpsys alarm | grep "$A" | head -5 > $S/alarm.txt
ok=1
{
grep -q "CHECK file true" $S/log.txt && echo "file=ok" || { echo "file=fail"; ok=0; }
grep -q "CHECK right right=29 missed= " $S/log.txt && echo "right=ok" || { echo "right=fail"; ok=0; }
grep -qE "CHECK cut right=26 missed=10:miss,11:miss,12:miss " $S/log.txt && echo "cut=ok" || { echo "cut=fail"; ok=0; }
grep -q "CHECK mic pieces=8" $S/log.txt && echo "mic=ok" || { echo "mic=fail"; ok=0; }
grep -q "CHECK reminder set=true" $S/log.txt && [ -s $S/alarm.txt ] && echo "reminder=ok" || { echo "reminder=fail"; ok=0; }
} | tee $S/status.txt
! grep -q fail $S/status.txt
