#!/bin/bash
# Prints why the app crashed in a simulator during this run, if it did.
shopt -s nullglob
sleep 10 # Reports are written a few seconds after a crash.
for report in ~/Library/Logs/DiagnosticReports/Bible-*.ips; do
  echo "::group::Crash report $(basename "$report")"
  tail -n +2 "$report" | jq '{captureTime, exception, termination, asi,
    exceptionFrames: [(.lastExceptionBacktrace // [])[:40][] | .symbol],
    frames: [.threads[.faultingThread].frames[:40][] | "\(.symbol) \(.sourceFile // ""):\(.sourceLine // "")"]}'
  echo "::endgroup::"
done
