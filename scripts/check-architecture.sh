#!/usr/bin/env bash
# Architecture rules for the Swift packages, as grep checks.
# By default it reads the files in CHANGED_FILES (set by the local quality gate); --all checks
# every tracked .swift file, which is what CI runs.
#
# Layout it expects (see docs/adr):
#   Packages/Features/<Feature>/Sources/<Feature>/{Presentation,Service,Domain,Data}/
#
#   Domain, Service   no SwiftUI, UIKit, SwiftData, WidgetKit; no URLSession, ModelContext,
#                     UserDefaults, or Keychain calls. They take plain data and return plain data.
#   Presentation      no SwiftData, URLSession, ModelContext, @Query. A view talks to its
#                     view model; the view model calls ONE use case.
#   Data              no SwiftUI or UIKit.
#   Everywhere        no Double/Float/CGFloat for money; no @unchecked Sendable or
#                     nonisolated(unsafe) without a "justified:" comment on the same line.
#   AI frameworks     FoundationModels, CoreML, NaturalLanguage, CreateML only in a Data/ layer
#                     (a provider adapter), never in Domain, Service or Presentation.
#   MonetaNetworking  no SwiftUI, UIKit, SwiftData, Security, Core, DesignSystem or feature imports (it must stay a reusable SDK-style package).
#   Everywhere        no hard-coded API key or token literal outside tests.
#   Packages          one .library product per feature (one public entry point); Core, DesignSystem
#                     and MonetaNetworking never depend on Features, and one feature never depends on
#                     or imports another feature (cross-feature calls go through closures wired in the app).
#
# Exception, per line: add   // arch-allow: <reason in words>   (reason must be 8+ characters).
# Exits 1 and lists every violation; exits 0 otherwise.
set -uo pipefail

ALL=0
[ "${1:-}" = "--all" ] && ALL=1

if [ "$ALL" -eq 1 ]; then
  files=$(git ls-files '*.swift' 2>/dev/null)
  packages=$(git ls-files '*Package.swift' 2>/dev/null)
else
  list=$(printf '%s\n' "${CHANGED_FILES:-}" | tr ' ' '\n')
  files=$(printf '%s\n' "$list" | grep -E '\.swift$' | grep -v 'Package\.swift$' || true)
  packages=$(printf '%s\n' "$list" | grep -E 'Package\.swift$' || true)
fi

violations=()

is_test() {
  case "$1" in
    *Tests/*|*UITests/*|*Tests.swift|*/Tests/*) return 0 ;;
  esac
  return 1
}

layer_of() {
  case "$1" in
    */MonetaNetworking/*) echo networking ;;
    */Domain/*) echo domain ;;
    */Service/*|*/Services/*|*/UseCases/*) echo service ;;
    */Data/*) echo data ;;
    */Presentation/*) echo presentation ;;
    *) echo other ;;
  esac
}

# scan FILE REGEX MESSAGE: report each non-comment, non-exempt match
scan() {
  local f="$1" re="$2" msg="$3" hits
  hits=$(grep -nE "$re" "$f" 2>/dev/null \
    | grep -vE '^[0-9]+:[[:space:]]*//' \
    | grep -vE 'arch-allow:[[:space:]]*[A-Za-z][^*]{7,}' || true)
  [ -z "$hits" ] && return 0
  while IFS= read -r h; do
    violations+=("$f:${h%%:*}: $msg")
  done <<<"$hits"
}

while IFS= read -r f; do
  [ -n "$f" ] && [ -f "$f" ] || continue
  is_test "$f" && continue
  case "$f" in */DerivedData/*|*/.build/*|*.generated.swift) continue ;; esac

  layer=$(layer_of "$f")
  case "$layer" in
    presentation)
      scan "$f" '^[[:space:]]*import[[:space:]]+(FoundationModels|CoreML|NaturalLanguage|CreateML)\b' \
        "presentation must not import AI frameworks; call a use case (rule: AI behind a provider)"
      ;;
  esac
  case "$layer" in
    domain|service)
      scan "$f" '^[[:space:]]*(@preconcurrency[[:space:]]+)?import[[:space:]]+(SwiftUI|UIKit|SwiftData|WidgetKit|AppIntents|FoundationModels|CoreML|NaturalLanguage|CreateML)\b' \
        "domain/service code must not import UI, persistence, widget or AI frameworks (rule: no framework in the domain; AI sits behind a provider in Data/)"
      scan "$f" '\b(URLSession|URLRequest|ModelContext|ModelContainer|UserDefaults|SecItem[A-Za-z]*)\b' \
        "domain/service code must reach I/O only through a repository protocol (rule: five layers, calls go one way)"
      ;;
    presentation)
      scan "$f" '^[[:space:]]*import[[:space:]]+SwiftData\b|\b(URLSession|URLRequest|ModelContext|ModelContainer)\b|@Query\b' \
        "presentation must not reach the data layer; call one use case from the view model (rule: only the next layer down)"
      ;;
    data)
      scan "$f" '^[[:space:]]*import[[:space:]]+(SwiftUI|UIKit)\b' \
        "the data layer must not import UI frameworks"
      ;;
    networking)
      scan "$f" '^[[:space:]]*import[[:space:]]+(SwiftUI|UIKit|SwiftData|Core|DesignSystem|Security|Auth|Accounts|Transactions|Transfers|Settings)\b' \
        "MonetaNetworking must stay UI-free, persistence-free and independent of the app (rule: reusable SDK-style package)"
      ;;
  esac

  scan "$f" '\b(amount|balance|total|fee|price|rate)[A-Za-z]*[[:space:]]*:[[:space:]]*(Double|Float|CGFloat)\b' \
    "money typed as Double/Float: use Decimal (Money)"
  scan "$f" '(([Aa]pi[_-]?[Kk]ey|[Ss]ecret|[Bb]earer)[A-Za-z_]*[[:space:]]*(=|:)[[:space:]]*"[A-Za-z0-9_-]{24,}"|"(sk-|sk_live_|AKIA|ghp_)[A-Za-z0-9_-]{16,}")' \
    "looks like a hard-coded key or token (rule: no secrets in the repo; keys live on the server or in the Keychain)"
  hits=$(grep -nE '@unchecked[[:space:]]+Sendable|nonisolated\(unsafe\)' "$f" 2>/dev/null \
    | grep -vE '^[0-9]+:[[:space:]]*//' \
    | grep -vE 'justified:[[:space:]]*[A-Za-z][^*]{7,}' \
    | grep -vE 'arch-allow:[[:space:]]*[A-Za-z][^*]{7,}' || true)
  if [ -n "$hits" ]; then
    while IFS= read -r h; do
      violations+=("$f:${h%%:*}: @unchecked Sendable / nonisolated(unsafe) needs a '// justified: <reason>' on the same line and an ADR")
    done <<<"$hits"
  fi
done <<EOF
$files
EOF

# Objective-C (CoreObjC): invisible to SwiftLint and to the Swift scans above.
#   Headers need NS_ASSUME_NONNULL_BEGIN; no floating point; only Core imports the module.
if [ "$ALL" -eq 1 ]; then
  objc=$(git ls-files '*.h' '*.m' 2>/dev/null)
else
  objc=$(printf '%s\n' "${CHANGED_FILES:-}" | tr ' ' '\n' | grep -E '\.(h|m)$' || true)
fi
while IFS= read -r f; do
  [ -n "$f" ] && [ -f "$f" ] || continue
  case "$f" in */.build/*|*/DerivedData/*) continue ;; esac
  case "$f" in
    *.h) grep -q 'NS_ASSUME_NONNULL_BEGIN' "$f" || violations+=("$f: header without NS_ASSUME_NONNULL_BEGIN") ;;
  esac
  scan "$f" '\b(double|float|CGFloat)\b' "no floating point in Objective-C code (money is Decimal)"
done <<EOF
$objc
EOF
while IFS= read -r f; do
  [ -n "$f" ] && [ -f "$f" ] || continue
  case "$f" in */Packages/Core/*|Packages/Core/*) continue ;; esac
  scan "$f" '^[[:space:]]*([a-z]+[[:space:]]+)?import[[:space:]]+CoreObjC\b' "only Core imports CoreObjC; use its Swift wrapper"
done <<EOF
$files
EOF

# Feature isolation: a feature's sources must not import another feature's module.
feature_names=$(ls Packages/Features 2>/dev/null | tr '\n' '|' | sed 's/|$//')
if [ -n "$feature_names" ]; then
  while IFS= read -r f; do
    [ -n "$f" ] && [ -f "$f" ] || continue
    case "$f" in Packages/Features/*) ;; *) continue ;; esac
    own=${f#Packages/Features/}
    own=${own%%/*}
    others=$(printf '%s' "$feature_names" | tr '|' '\n' | grep -vx "$own" | tr '\n' '|' | sed 's/|$//')
    [ -n "$others" ] || continue
    scan "$f" "^[[:space:]]*([a-z]+[[:space:]]+)?import[[:space:]]+($others)\\b" \
      "a feature must not import another feature; pass a closure from the app instead (rule: features are independent)"
  done <<EOF
$files
EOF
fi

# Package rules
while IFS= read -r p; do
  [ -n "$p" ] && [ -f "$p" ] || continue
  case "$p" in
    */Features/*/Package.swift)
      n=$(grep -cE '^[[:space:]]*\.library\(' "$p" 2>/dev/null)
      if [ "${n:-0}" -gt 1 ]; then
        violations+=("$p: $n library products. A feature exposes exactly one public entry point (rule: one public entry point per feature)")
      fi
      if grep -qE '\.package\(path:[[:space:]]*"\.\./[A-Za-z]' "$p" 2>/dev/null; then
        violations+=("$p: a feature must not depend on another feature package (rule: features are independent; wire them in the app)")
      fi
      ;;
    */Core/Package.swift|*/DesignSystem/Package.swift|*/MonetaNetworking/Package.swift|*/NetworkingBridge/Package.swift|*/Observability/Package.swift|*/Sync/Package.swift)
      if grep -qE '"Features"|/Features/|\.package\(path:[[:space:]]*"[^"]*Features' "$p" 2>/dev/null; then
        violations+=("$p: shared code must never depend on a feature (rule: shared/ never imports a feature)")
      fi
      ;;
  esac
done <<EOF
$packages
EOF

[ ${#violations[@]} -eq 0 ] && exit 0

echo "Architecture violations (see docs/adr):"
for v in "${violations[@]}"; do echo "  $v"; done
echo "Fix the code, not the check. A real exception takes '// arch-allow: <reason>' and a reviewer's approval."
exit 1
