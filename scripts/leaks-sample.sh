#!/usr/bin/env bash
# Samples `leaks` on the running Moneta simulator process while a UI test drives the app.
#
#   bash scripts/leaks-sample.sh            # runs the English journey test and samples 5 times
#   bash scripts/leaks-sample.sh stacks     # same, with malloc stack logging so blocks get a call stack
#
# Needs the iPhone 18 Pro simulator from docs/testing.md. Output: one line per sample. The full
# `leaks` report of each sample is kept in build/leaks/sample-N.txt.
set -uo pipefail
cd "$(git rev-parse --show-toplevel)"
out=build/leaks
mkdir -p "$out"
find "$out" -name 'sample-*.txt' -delete

if [ "${1:-}" = stacks ]; then export TEST_RUNNER_LEAKS_STACKS=1; fi
xcodebuild test -project Moneta.xcodeproj -scheme Moneta \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2' \
  -only-testing:MonetaUITests/JourneyUITests/testTheFullJourneyInEnglish \
  -derivedDataPath build/dd > "$out/xcodebuild.log" 2>&1 &
runner=$!

samples=0
for _ in $(seq 1 90); do
  pid=$(ps -axo pid,command | grep "Bundle/Application/.*/Moneta.app/Moneta " | grep -v grep | awk '{print $1}' | head -1)
  if [ -n "$pid" ]; then
    samples=$((samples + 1))
    leaks "$pid" > "$out/sample-$samples.txt" 2>&1
    echo "sample $samples: $(grep -E 'Process [0-9]+: [0-9]+ leaks' "$out/sample-$samples.txt" || echo 'app was not ready')"
    [ "$samples" -ge 5 ] && break
    sleep 5
  else
    sleep 2
  fi
done
wait "$runner"
grep -E "Test Case.*(passed|failed)" "$out/xcodebuild.log" | tail -1
