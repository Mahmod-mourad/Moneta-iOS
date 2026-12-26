#!/usr/bin/env bash
# Records Instruments' Time Profiler while a UI test drives the app on the simulator, then prints how long
# Moneta's own functions were on the CPU.
#
#   bash scripts/time-profile.sh [seconds]     # 40 by default: launch, loading 10,000 rows, first scrolls
#
# `xctrace --attach` cannot find a simulator process, so this records every process and keeps Moneta's. The trace
# therefore names other programs that run on this Mac. It stays in build/, which is not committed: do not share it.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
out=build/profile; mkdir -p "$out"
trace="$out/$(date +%Y%m%d-%H%M%S).trace"
destination='platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2'

xcodegen generate > /dev/null
xcodebuild build-for-testing -project Moneta.xcodeproj -scheme Moneta -destination "$destination" \
  -derivedDataPath build/dd > "$out/build.log" 2>&1
TEST_RUNNER_MEASURE_SCROLL=1 xcodebuild test-without-building -project Moneta.xcodeproj -scheme Moneta \
  -destination "$destination" -derivedDataPath build/dd \
  -only-testing:MonetaUITests/ScrollPerformanceUITests/testScrollCollectionView > "$out/test.log" 2>&1 &
test_run=$!
trap 'kill "$test_run" 2> /dev/null || true' EXIT

for _ in $(seq 120); do
  pgrep -f 'Bundle/Application/.*/Moneta.app/Moneta( |$)' > /dev/null && break
  sleep 1
done
simulator=$(xcrun simctl list devices booted | sed -nE 's/^ *iPhone 18 Pro \(([0-9A-F-]+)\).*/\1/p' | head -1)
[ -n "$simulator" ] || { echo "No booted iPhone 18 Pro. See $out/test.log" >&2; exit 1; }
xcrun xctrace record --template 'Time Profiler' --device "$simulator" --all-processes \
  --time-limit "${1:-40}s" --output "$trace" > "$out/xctrace.log" 2>&1 || true
[ -d "$trace" ] || { echo "Nothing was recorded. See $out/xctrace.log" >&2; exit 1; }
wait "$test_run" || echo "The UI test failed, so the numbers below may cover less than usual. See $out/test.log" >&2
xcrun xctrace export --input "$trace" --output "$out/profile.xml" \
  --xpath '/trace-toc/run[@number="1"]/data/table[@schema="time-profile"]' > /dev/null
python3 scripts/time-profile.py "$out/profile.xml"
