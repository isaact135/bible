#!/bin/bash
# Runs the UI tests on one simulator and keeps their screenshots: walk.sh <simulator id> <name> [xcodebuild arguments]
set -uo pipefail
xcrun simctl bootstatus "$1" -b
mkdir -p screenshots
xcrun simctl io "$1" recordVideo --codec=h264 --force "screenshots/$2.mp4" &
video=$!
xcodebuild test-without-building -project Bible.xcodeproj -scheme Bible \
  -destination "id=$1" -derivedDataPath build -resultBundlePath "$2.xcresult" "${@:3}"
status=$?
kill -INT $video; wait $video
xcrun simctl shutdown "$1"
xcrun xcresulttool export attachments --path "$2.xcresult" --output-path "screenshots/$2"
if [ $status -ne 0 ]; then
  xcrun xcresulttool get test-results summary --path "$2.xcresult" | jq .testFailures
fi
exit $status
