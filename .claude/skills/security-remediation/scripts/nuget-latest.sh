#!/usr/bin/env bash
# Latest stable version of NuGet packages, optionally within a major. Never guess a version.
# usage: nuget-latest.sh [--major 8] <package-id> [...]
set -u
MAJOR=""; [ "${1:-}" = "--major" ] && { MAJOR="$2"; shift 2; }
for p in "$@"; do
  id=$(echo "$p" | tr '[:upper:]' '[:lower:]')
  v=$(curl -s "https://api.nuget.org/v3-flatcontainer/$id/index.json" | python3 -c "
import json,sys
vs=[x for x in json.load(sys.stdin)['versions'] if '-' not in x]
m='$MAJOR'
if m: vs=[x for x in vs if x.split('.')[0]==m]
vs.sort(key=lambda s: tuple(int(n) for n in s.split('.')))
print(vs[-1] if vs else '(none)')" 2>/dev/null || echo "(lookup failed)")
  printf "%-55s %s\n" "$p" "$v"
done
