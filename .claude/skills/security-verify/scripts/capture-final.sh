#!/usr/bin/env bash
# Re-run the step 1 baseline capture and the step 2 scanner set with the 03-final prefix.
# usage: capture-final.sh <repo-root> <solution.sln> <evidence-dir>
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="${1:?repo root}"; SLN="${2:?solution}"; OUT="${3:?evidence dir}"
"$HERE/../../security-overview/scripts/capture-baseline.sh" "$SLN" "$OUT" 03-final
"$HERE/../../security-scan/scripts/run-scanners.sh" "$ROOT" "$OUT" --prefix 03-final --sln "$SLN" --no-history
echo
echo "compare with 01-baseline-* and 02-* in $OUT"
