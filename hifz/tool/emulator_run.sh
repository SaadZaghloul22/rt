#!/bin/bash
# The release build on an emulator in flight mode: the real speech engine on a recorded recitation, the microphone and the reminder.
mkdir -p screenshots; S=screenshots; A=com.quranrecall.hifz
curl -sfL --retry 3 -o fatiha.wav https://raw.githubusercontent.com/lonely-v3n1x/quran-asr/HEAD/tests/data/fatiha.wav
mkdir -p au; for y in $(seq -w 1 98); do curl -sfL --retry 3 -o au/0$y.mp3 https://everyayah.com/data/Husary_128kbps/0190$y.mp3; echo "file '$PWD/au/0$y.mp3'" >> au.txt; done
which ffmpeg > /dev/null || { sudo apt-get update -qq; sudo apt-get install -y -qq ffmpeg > /dev/null; }
ffmpeg -v error -f concat -safe 0 -i au.txt -ac 1 -ar 16000 long.wav; ls -la long.wav
flutter build apk --release -t tool/check_main.dart > $S/build.txt 2>&1 || { tail -60 $S/build.txt; echo "build=fail" > $S/status.txt; exit 1; }
BT=$ANDROID_HOME/build-tools/$(ls $ANDROID_HOME/build-tools | sort -V | tail -1)
keytool -genkeypair -keystore t.jks -storepass android -keypass android -alias t -keyalg RSA -keysize 2048 -validity 100 -dname "CN=T" > /dev/null 2>&1
$BT/apksigner sign --ks t.jks --ks-pass pass:android --out t.apk build/app/outputs/flutter-apk/app-release.apk
$BT/aapt2 dump permissions t.apk | tee $S/permissions.txt; ls -la t.apk >> $S/permissions.txt
adb shell settings put global hide_error_dialogs 1
adb install -r -g t.apk; adb logcat -c
adb shell cmd connectivity airplane-mode enable; sleep 3
adb shell monkey -p $A -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
sleep 6
adb root > /dev/null; sleep 4; adb wait-for-device
D=/sdcard/Android/data/$A/files; adb shell mkdir -p $D; adb push long.wav $D/long.wav; adb push fatiha.wav $D/fatiha.wav; adb shell chmod -R 777 $D
for i in $(seq 1 330); do sleep 5; adb logcat -d | grep -q "CHECK end" && break; done
adb logcat -d | grep "CHECK " | sed 's/.*CHECK/CHECK/' | tee $S/log.txt
adb logcat -d | grep -E "FATAL|AndroidRuntime|E flutter|onnx" | tail -40 > $S/errors.txt
{ adb shell dumpsys vibrator_manager; adb shell dumpsys vibrator; } 2>/dev/null | grep "$A" | head -5 > $S/vibrator.txt
adb shell dumpsys alarm | grep "$A" | head -5 > $S/alarm.txt
ok=1
{
grep -q "CHECK net none" $S/log.txt && ! grep -q "permission.INTERNET" $S/permissions.txt && echo "offline=ok" || { echo "offline=fail"; ok=0; }
grep -q "CHECK open true" $S/log.txt && echo "open=ok" || { echo "open=fail"; ok=0; }
grep -q "CHECK right alerts=0 at= right=29 missed= " $S/log.txt && echo "right=ok" || { echo "right=fail"; ok=0; }
grep -qE "CHECK cut alerts=1 at=[0-9]+ right=26 missed=10:miss,11:miss,12:miss " $S/log.txt && echo "cut=ok" || { echo "cut=fail"; ok=0; }
grep -qE "CHECK again alerts=0 at= right=[1-9].* missed= " $S/log.txt && echo "again=ok" || { echo "again=fail"; ok=0; }
grep -qE "CHECK find at=1:[12] " $S/log.txt && echo "find=ok" || { echo "find=fail"; ok=0; }
grep -qE "CHECK drill .*0\.read\.1:true" $S/log.txt && echo "drill=ok" || { echo "drill=fail"; ok=0; }
grep -q "CHECK alert given" $S/log.txt && grep -q "$A" $S/vibrator.txt && echo "alert=ok" || { echo "alert=fail"; ok=0; }
grep -q "CHECK mic pieces=8" $S/log.txt && echo "mic=ok" || { echo "mic=fail"; ok=0; }
[ "$(grep -cE "CHECK turn (said12s|said|slipped).1 shown=[0-9]{1,3} " $S/log.txt)" = 3 ] && [ "$(grep -cE "CHECK turn (said12s|said|slipped) saved=1" $S/log.txt)" = 3 ] && echo "turn=ok" || { echo "turn=fail"; ok=0; }
grep -qE "CHECK long .* words=([0-9]+) reached=\1 .* none=0 " $S/log.txt && echo "long=ok" || { echo "long=fail"; ok=0; }
grep -q "CHECK pause right" $S/log.txt && echo "pause=ok" || { echo "pause=fail"; ok=0; }
grep -q "CHECK reminder set=true" $S/log.txt && [ -s $S/alarm.txt ] && echo "reminder=ok" || { echo "reminder=fail"; ok=0; }
} | tee $S/status.txt
! grep -q fail $S/status.txt
