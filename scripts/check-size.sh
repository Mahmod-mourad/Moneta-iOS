#!/usr/bin/env bash
# File-length limit for Swift sources: 250 non-blank, non-comment lines per file (see docs/adr).
# SwiftLint checks function length and complexity. This checks the file length.
#
# By default it reads the files in CHANGED_FILES (set by the local quality gate); --all checks
# every tracked file instead, which is what CI runs.
#
#   check-size.sh                    # changed .swift files, from CHANGED_FILES
#   check-size.sh --all              # every tracked .swift file (CI)
#   check-size.sh --ext swift,h,m    # other extensions
#
# Counts non-blank, non-comment lines (// lines and /* */ blocks). Limits:
# SIZE_MAX_LINES (default 250) for source, SIZE_MAX_TEST_LINES (default 400)
# for tests. Skips generated code, migrations, and build output.
#
# Exception, per file, approved in review: a comment anywhere in the file with
#   size-limit: allow <the reason, in words>
# A bare "size-limit: allow" with no reason doesn't count.
#
# Exits 1 and lists every file over its limit; exits 0 otherwise.
set -uo pipefail

MAX="${SIZE_MAX_LINES:-250}"
MAX_TEST="${SIZE_MAX_TEST_LINES:-400}"
EXTS="swift"
ALL=0

while [ $# -gt 0 ]; do
  case "$1" in
    --all) ALL=1; shift ;;
    --ext) EXTS="${2:-}"; shift 2 ;;
    *) echo "check-size.sh: unknown argument '$1'" >&2; exit 2 ;;
  esac
done

ext_re=$(printf '%s' "$EXTS" | tr ',' '|')

if [ "$ALL" -eq 1 ]; then
  files=$(git ls-files 2>/dev/null)
else
  files=$(printf '%s\n' "${CHANGED_FILES:-}" | tr ' ' '\n')
fi

is_skipped() {
  case "$1" in
    */Migrations/*|Migrations/*|*/migrations/*|migrations/*) return 0 ;;
    */obj/*|obj/*|*/bin/*|bin/*|*/node_modules/*) return 0 ;;
    # Gradle build output. Only for Kotlin: a build/ folder elsewhere can hold
    # real source (a build script, a build feature).
    */build/*.kt|build/*.kt|*/build/*.kts|build/*.kts) return 0 ;;
    *.generated.swift|*/DerivedData/*|*/.build/*|.build/*|*.g.cs|*.g.i.cs|*.Designer.cs|*.designer.cs|*ModelSnapshot.cs|*.generated.*|*/generated/*|generated/*) return 0 ;;
  esac
  return 1
}

is_test() {
  case "$1" in
    *.Tests/*|*/tests/*|tests/*|*/test/*|test/*|*/androidTest/*|*Tests.cs|*Test.cs|*Test.kt|*Tests/*|*UITests/*|*Tests.swift|*.test.*|*.spec.*) return 0 ;;
  esac
  return 1
}

code_lines() {
  awk '
    {
      line = $0
      if (inblock) {
        p = index(line, "*/")
        if (!p) next
        inblock = 0
        line = substr(line, p + 2)
      }
      gsub(/^[ \t\r]+|[ \t\r]+$/, "", line)
      if (line == "") next
      if (substr(line, 1, 2) == "//") next
      if (substr(line, 1, 2) == "/*") {
        if (!index(substr(line, 3), "*/")) inblock = 1
        next
      }
      n++
    }
    END { print n + 0 }
  ' "$1"
}

over=()
while IFS= read -r f; do
  [ -n "$f" ] || continue
  grep -qE "\.(${ext_re})$" <<<"$f" || continue
  [ -f "$f" ] || continue
  is_skipped "$f" && continue
  grep -qE 'size-limit: allow[^A-Za-z0-9]*[A-Za-z][^*]{7,}' "$f" && continue
  limit="$MAX"
  is_test "$f" && limit="$MAX_TEST"
  n=$(code_lines "$f")
  [ "$n" -gt "$limit" ] && over+=("$f: $n lines (limit $limit)")
done <<EOF
$files
EOF

[ ${#over[@]} -eq 0 ] && exit 0

echo "Files over the size limit (non-blank, non-comment lines):"
for o in "${over[@]}"; do echo "  $o"; done
echo "Split each at a seam: one file per use-case, reads apart from writes, one"
echo "component per region. The limit is in CONTEXT.md and docs/adr."
exit 1
