#!/usr/bin/env bash
# Real line coverage per package, from xcodebuild + xccov. Prints two numbers per package:
#   all    every source file of the package (tests and generated files excluded)
#   logic  only Domain, Service and Data folders (the number worth quoting), or all sources
#          for the packages that have no such folders (Core, MonetaNetworking, NetworkingBridge)
# Usage: scripts/coverage.sh [Package ...]   (default: every package)
# Output: build/coverage/<Package>.xcresult and a table on stdout.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="${COVERAGE_DESTINATION:-platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2}"
OUT="$ROOT/build/coverage"
mkdir -p "$OUT"

path_for() {
  case "$1" in
    Core|DesignSystem|MonetaNetworking|NetworkingBridge|Observability|Sync) echo "Packages/$1" ;;
    Accounts|Auth|Budgets|Glance|Insights|Privacy|Receipts|Reports|Settings|Transactions|Transfers) echo "Packages/Features/$1" ;;
    *) return 1 ;;
  esac
}

if [ "$#" -gt 0 ]; then packages=("$@"); else
  packages=(Core DesignSystem MonetaNetworking NetworkingBridge Observability Sync Auth Accounts Transactions Transfers Settings Insights Budgets Privacy Reports Glance Receipts)
fi

printf '%-18s %10s %10s %8s\n' Package "all" "logic" "tests"
for name in "${packages[@]}"; do
  dir="$(path_for "$name")" || { echo "unknown package: $name" >&2; continue; }
  bundle="$OUT/$name.xcresult"
  rm -rf "$bundle"
  log="$OUT/$name.log"
  # The pictures of the design system are for a device in English (ADR 017).
  language=(); [ "$name" = DesignSystem ] && language=(-testLanguage en -testRegion US)
  (cd "$ROOT/$dir" && xcodebuild test -scheme "$name" -destination "$DEST" ${language[@]+"${language[@]}"} \
    -enableCodeCoverage YES -resultBundlePath "$bundle" >"$log" 2>&1)
  status=$?
  if [ ! -d "$bundle" ]; then
    printf '%-18s %10s\n' "$name" "no result (see $log)"
    continue
  fi
  tests="$(grep -Eo 'Test run with [0-9]+ test' "$log" | tail -1 | grep -Eo '[0-9]+')"
  xcrun xccov view --report --json "$bundle" 2>/dev/null | python3 -c '
import json, sys
report = json.load(sys.stdin)
name, tests, status = sys.argv[1], sys.argv[2], sys.argv[3]
def pct(covered, total):
    return "n/a" if total == 0 else "%.1f%%" % (100.0 * covered / total)
all_c = all_t = logic_c = logic_t = 0
has_layers = False
files = []
for target in report.get("targets", []):
    for f in target.get("files", []):
        p = f["path"]
        if "/Sources/" not in p or "/Tests/" in p or p.endswith(".generated.swift"):
            continue
        files.append(f)
        if any("/%s/" % d in p for d in ("Domain", "Service", "Data")):
            has_layers = True
for f in files:
    all_c += f["coveredLines"]; all_t += f["executableLines"]
    p = f["path"]
    if not has_layers or any("/%s/" % d in p for d in ("Domain", "Service", "Data")):
        logic_c += f["coveredLines"]; logic_t += f["executableLines"]
flag = "" if status == "0" else "  (tests exit %s)" % status
print("%-18s %10s %10s %8s%s" % (name, pct(all_c, all_t), pct(logic_c, logic_t), tests or "?", flag))
' "$name" "${tests:-}" "$status"
done
