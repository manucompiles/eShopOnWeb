#!/usr/bin/env bash
# Fetch advisory details from the GitHub Advisory Database.
# usage: advisories.sh <out.tsv> GHSA-xxxx-xxxx-xxxx [...]
#        advisories.sh <out.tsv> --from-scan <vulnerable-packages.txt>
# Needs the gh CLI, authenticated. Columns: ghsa, cve, severity, cvss, cwes, nuget ranges -> first patched, summary
set -u
OUT="${1:?output tsv}"; shift
if [ "${1:-}" = "--from-scan" ]; then IDS=$(grep -oE 'GHSA-[a-z0-9]{4}-[a-z0-9]{4}-[a-z0-9]{4}' "${2:?scan file}" | sort -u); else IDS="$*"; fi
printf "ghsa_id\tcve_id\tseverity\tcvss\tcwes\tnuget_ranges_and_first_patched\tsummary\n" > "$OUT"
for id in $IDS; do
  gh api "/advisories/$id" --jq '[.ghsa_id, (.cve_id // ""), .severity, ((.cvss.score // "")|tostring), ([.cwes[].cwe_id]|join("+")), ([.vulnerabilities[] | select(.package.ecosystem=="nuget") | .package.name + " " + .vulnerable_version_range + " -> " + (.first_patched_version // "none")] | join(" | ")), .summary] | @tsv' >> "$OUT" 2>/dev/null \
    || printf "%s\t\tlookup failed\t\t\t\t\n" "$id" >> "$OUT"
done
echo "$(($(wc -l < "$OUT")-1)) advisories -> $OUT"
column -t -s $'\t' "$OUT" | cut -c1-160
