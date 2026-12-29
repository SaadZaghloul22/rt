#!/bin/bash
# Does the notification work in a release build? Runs once without res/raw/keep.xml (how the app was) and once with it.
mkdir -p screenshots; S=screenshots; K=android/app/src/main/res/raw/keep.xml; A=com.fxrates.convert
BT=$ANDROID_HOME/build-tools/$(ls $ANDROID_HOME/build-tools | sort -V | tail -1)
keytool -genkeypair -keystore t.jks -storepass android -keypass android -alias t -keyalg RSA -keysize 2048 -validity 100 -dname "CN=T" > /dev/null 2>&1
one() { # name
  flutter build apk --release -t tool/reminder_check.dart > $S/build-$1.txt 2>&1 || { tail -40 $S/build-$1.txt; echo "$1=build failed" >> $S/status.txt; return; }
  $BT/apksigner sign --ks t.jks --ks-pass pass:android --out t.apk build/app/outputs/flutter-apk/app-release.apk
  adb uninstall $A > /dev/null 2>&1; adb install -r -g t.apk; adb logcat -c
  adb shell monkey -p $A -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  for i in $(seq 1 20); do sleep 3; adb logcat -d | grep "CHECK " > $S/log-$1.txt && break; done
  sleep 3; adb shell dumpsys notification | grep "$A" | head -5 > $S/android-$1.txt
  cat $S/log-$1.txt $S/android-$1.txt
  if grep -q "CHECK set=true" $S/log-$1.txt && [ -s $S/android-$1.txt ]; then echo "$1=ok" >> $S/status.txt; else echo "$1=fail" >> $S/status.txt; fi
}
rm -f $S/status.txt
mv $K /tmp/keep.xml; one before; mv /tmp/keep.xml $K; one after
cat $S/status.txt; grep -q "after=ok" $S/status.txt
