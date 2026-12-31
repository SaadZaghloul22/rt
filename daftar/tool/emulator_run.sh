#!/bin/bash
# The release build on an emulator: documents made on the phone, and the contacts app opening the customers file.
mkdir -p screenshots; S=screenshots; A=com.daftar.duyun
flutter build apk --release -t tool/check_main.dart > $S/build.txt 2>&1 || { tail -60 $S/build.txt; echo "build=fail" > $S/status.txt; exit 1; }
BT=$ANDROID_HOME/build-tools/$(ls $ANDROID_HOME/build-tools | sort -V | tail -1)
keytool -genkeypair -keystore t.jks -storepass android -keypass android -alias t -keyalg RSA -keysize 2048 -validity 100 -dname "CN=T" > /dev/null 2>&1
$BT/apksigner sign --ks t.jks --ks-pass pass:android --out t.apk build/app/outputs/flutter-apk/app-release.apk
adb shell settings put global hide_error_dialogs 1
adb install -r -g t.apk; adb logcat -c
adb shell monkey -p $A -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
for i in $(seq 1 40); do sleep 4; adb logcat -d | grep -q "CHECK end" && break; done
sleep 6
adb logcat -d | grep "CHECK " | sed 's/.*CHECK/CHECK/' | tee $S/log.txt
adb logcat -d | grep -E "FATAL|AndroidRuntime|E flutter" | tail -40 > $S/errors.txt
adb shell dumpsys activity activities | grep -E "topResumedActivity|mResumedActivity" | head -3 > $S/top.txt; cat $S/top.txt
adb exec-out screencap -p > $S/contacts.png
adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1; adb pull /sdcard/ui.xml $S/ui.xml > /dev/null 2>&1
adb pull /sdcard/Android/data/$A/files/invoice.pdf $S/device_invoice.pdf; adb pull /sdcard/Android/data/$A/files/invoice.png $S/device_invoice.png
# Accept the import, then look for the saved people.
B=$(grep -oE 'text="(OK|Import|IMPORT|Save|Device)"[^>]*bounds="\[[0-9]+,[0-9]+\]\[[0-9]+,[0-9]+\]"' $S/ui.xml | head -1 | grep -oE '\[[0-9]+,[0-9]+\]\[[0-9]+,[0-9]+\]' | tr '][,' '   ')
if [ -n "$B" ]; then set -- $B; adb shell input tap $((($1+$3)/2)) $((($2+$4)/2)); sleep 12; adb exec-out screencap -p > $S/contacts2.png; fi
adb shell content query --uri content://com.android.contacts/data/phones --projection display_name:data1 > $S/saved.txt 2>&1; cat $S/saved.txt
{
grep -q "CHECK pdf bytes=" $S/log.txt && echo "pdf=ok" || echo "pdf=fail"
grep -q "CHECK long pages=" $S/log.txt && echo "long=ok" || echo "long=fail"
grep -q "CHECK contacts opened=true" $S/log.txt && echo "contacts=ok" || echo "contacts=fail"
grep -q "966551234567" $S/saved.txt && echo "saved=ok" || echo "saved=unknown"
} | tee $S/status.txt
! grep -q fail $S/status.txt
