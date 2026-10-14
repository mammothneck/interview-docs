#!/bin/bash
# Low-cost progress check: question count, line count and the last heading per file.
# Usage: status.sh [folder]   (default: all numbered folders)
cd "$(dirname "$0")/../../../.." || exit 1
dirs=("${1:-}")
[ -z "$1" ] && dirs=([0-9][0-9]-*/)
for d in "${dirs[@]}"; do
  echo "== ${d%/}"
  for f in "${d%/}"/*.md; do
    [ -e "$f" ] || continue
    q=$(grep -c '^### Q' "$f")
    l=$(wc -l <"$f" | tr -d ' ')
    last=$(grep '^### Q' "$f" | tail -1 | cut -c1-70)
    flag=""; [ "$l" -lt 120 ] && [ "$(basename "$f")" != README.md ] && flag="  <-- STUB/INCOMPLETE?"
    printf "  %4s Q %6s lines  %-50s %s%s\n" "$q" "$l" "$(basename "$f")" "$last" "$flag"
  done
done
