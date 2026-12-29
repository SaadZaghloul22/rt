#!/usr/bin/env bash
set -u
mkdir -p screenshots
bash tool/reminder_check.sh; REM=$?
# The live-rates walk needs the network and the ads consent form out of the way: never let it hold the whole job.
timeout 600 flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/app_test.dart > screenshots/drive.txt 2>&1
MAIN=$?
echo "main=$MAIN" >> screenshots/status.txt
grep -E "Some tests|All tests|EXCEPTION|Expected|Actual" screenshots/drive.txt | head -30
[ $REM -eq 0 ]
