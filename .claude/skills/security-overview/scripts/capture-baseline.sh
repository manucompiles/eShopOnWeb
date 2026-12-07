#!/usr/bin/env bash
# Capture baseline (or final) evidence for a .NET solution.
# usage: capture-baseline.sh <solution.sln> <evidence-dir> [prefix]
#   prefix defaults to 01-baseline; step 5 uses 03-final
set -u
SLN="${1:?solution file}"; OUT="${2:?evidence dir}"; PREFIX="${3:-01-baseline}"
mkdir -p "$OUT"
ROOT="$(cd "$(dirname "$SLN")" && pwd)"
echo "restore"; dotnet restore "$SLN" >/dev/null 2>&1 || { echo "restore failed"; exit 1; }
echo "vulnerable packages per project"
: > "$OUT/$PREFIX-vulnerable-packages.txt"
dotnet sln "$SLN" list | grep -E '\.csproj$' | while read -r p; do
  dotnet list "$ROOT/$p" package --vulnerable --include-transitive 2>&1 \
    | grep -vE '^\s*$|Determining|sources were used|nuget.org' >> "$OUT/$PREFIX-vulnerable-packages.txt"
done
echo "outdated packages"
dotnet list "$SLN" package --outdated 2>&1 | grep -vE '^\s*$' > "$OUT/$PREFIX-outdated-packages.txt"
echo "tests"
dotnet test "$SLN" 2>&1 | grep -vE 'warning|^\s*$' > "$OUT/$PREFIX-tests.txt"
echo
echo "summary"
echo "  projects with vulnerable packages: $(grep -c 'has the following vulnerable' "$OUT/$PREFIX-vulnerable-packages.txt")"
echo "  distinct flagged packages:         $(grep -E '^\s*>' "$OUT/$PREFIX-vulnerable-packages.txt" | awk '{print $2}' | sort -u | wc -l)"
grep -E 'Passed!|Failed!' "$OUT/$PREFIX-tests.txt" | sed 's/^/  /'
