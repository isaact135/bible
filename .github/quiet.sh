#!/bin/bash
# Turns off a new simulator's background services before it first boots: quiet.sh <simulator id>
# On a 3-core runner they otherwise keep every core busy for 15 minutes or more. launchd reads this file at boot. Apple
# doesn't document it, so if a later Xcode ignores it, the tests still run, only slower.
set -euo pipefail
store="/private/var/tmp/com.apple.CoreSimulator.SimDevice.$1"
mkdir -p "$store"
{
  echo '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict>'
  grep -v '^#' .github/quiet-services.txt | sed 's|.*|<key>&</key><true/>|'
  echo '</dict></plist>'
} > "$store/disabled.plist"
plutil -lint "$store/disabled.plist"
