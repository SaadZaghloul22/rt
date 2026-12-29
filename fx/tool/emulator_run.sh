#!/usr/bin/env bash
set -u
mkdir -p screenshots
flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/app_test.dart > screenshots/drive.txt 2>&1
MAIN=$?
echo "main=$MAIN" > screenshots/status.txt
grep -E "Some tests|All tests|EXCEPTION|Expected|Actual" screenshots/drive.txt | head -30
mv screenshots/status.txt /tmp/main.txt
bash tool/reminder_check.sh; REM=$?
cat /tmp/main.txt >> screenshots/status.txt
[ $MAIN -eq 0 ] && [ $REM -eq 0 ]
