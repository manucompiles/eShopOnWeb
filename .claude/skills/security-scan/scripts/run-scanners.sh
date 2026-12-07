#!/usr/bin/env bash
# Run the container-based scanners and the .NET security analyzers; write evidence files.
# usage: run-scanners.sh <repo-root> <evidence-dir> [--prefix 02] [--sln <solution.sln>] [--no-history]
# Needs docker. Pulls aquasec/trivy, semgrep/semgrep, zricethezav/gitleaks on first use.
set -u
ROOT="$(cd "${1:?repo root}" && pwd)"; OUT="$(mkdir -p "${2:?evidence dir}" && cd "$2" && pwd)"; shift 2
PREFIX="02"; SLN=""; HISTORY=1
while [ $# -gt 0 ]; do case "$1" in
  --prefix) PREFIX="$2"; shift 2;; --sln) SLN="$2"; shift 2;; --no-history) HISTORY=0; shift;; *) echo "unknown arg $1"; exit 2;; esac; done
strip() { sed -E 's/\x1b\[[0-9;]*m//g'; }
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/trivy"; mkdir -p "$CACHE"
EXCL=(--exclude '**/bin/**' --exclude '**/obj/**' --exclude '**/wwwroot/lib/**' --exclude 'docs/**')
GITLEAKS_CFG=(); [ -f "$ROOT/.gitleaks.toml" ] && GITLEAKS_CFG=(--config /src/.gitleaks.toml)

echo "trivy"
docker run --rm -v "$ROOT":/src:ro -v "$CACHE":/root/.cache aquasec/trivy:latest \
  fs --scanners vuln,secret,misconfig --skip-dirs '/src/**/bin' --skip-dirs '/src/**/obj' --format table /src 2>/dev/null | strip > "$OUT/$PREFIX-trivy.txt"
echo "semgrep"
docker run --rm -v "$ROOT":/src:ro semgrep/semgrep:latest semgrep scan \
  --config p/csharp --config p/owasp-top-ten --config p/security-audit --config p/secrets "${EXCL[@]}" --metrics off --text /src 2>&1 \
  | strip | grep -vE '^\s*$|Scan Status|Semgrep Code|Supply Chain|Scan skipped|SEMGREP_APP|^ +\|' > "$OUT/$PREFIX-semgrep.txt"
echo "gitleaks (working tree)"
docker run --rm --user "$(id -u):$(id -g)" -v "$ROOT":/src:ro -v "$OUT":/out zricethezav/gitleaks:latest detect --source /src "${GITLEAKS_CFG[@]}" \
  --no-git --no-banner --exit-code 0 --report-format json --report-path "/out/$PREFIX-gitleaks-working-tree.json" >/dev/null 2>&1
if [ "$HISTORY" = 1 ]; then echo "gitleaks (history)"
docker run --rm --user "$(id -u):$(id -g)" -v "$ROOT":/src:ro -v "$OUT":/out zricethezav/gitleaks:latest detect --source /src "${GITLEAKS_CFG[@]}" \
  --no-banner --exit-code 0 --report-format json --report-path "/out/$PREFIX-gitleaks-history.json" >/dev/null 2>&1; fi
# redact: the evidence must not re-leak what was found
python3 - "$OUT" "$PREFIX" <<'PY'
import json, sys, glob, os
out, prefix = sys.argv[1], sys.argv[2]
for f in glob.glob(os.path.join(out, f"{prefix}-gitleaks-*.json")):
    try:
        d = json.load(open(f))
        for x in d:
            for k in ("Secret", "Match", "Line"):
                v = x.get(k)
                if v: x[k] = v[:4] + f"<redacted {len(v)-4} chars>"
        json.dump(d, open(f, "w"), indent=1)
    except Exception as e:
        print(f"  warning: could not redact {os.path.basename(f)}: {e}. Do not commit it unredacted.")
PY
if [ -n "$SLN" ]; then echo ".NET security analyzers"
  dotnet build "$SLN" --no-restore --no-incremental -p:AnalysisLevel=latest-all -p:AnalysisModeSecurity=All -clp:NoSummary 2>&1 \
    | grep -E 'warning (CA2100|CA2109|CA2119|CA2153|CA23[0-9]{2}|CA3[0-9]{3}|CA5[0-9]{3})' \
    | sed -E "s|$ROOT/||; s| \[.*\]$||" | sort -u > "$OUT/$PREFIX-dotnet-security-analyzers.txt"; fi
echo
echo "summary"
printf "  trivy:     %s\n" "$(grep -E '^Total:|^Failures:' "$OUT/$PREFIX-trivy.txt" | tr '\n' ' ')"
printf "  semgrep:   %s\n" "$(grep -iE 'findings' "$OUT/$PREFIX-semgrep.txt" | tail -1)"
printf "  gitleaks:  tree %s" "$(python3 -c "import json;print(len(json.load(open('$OUT/$PREFIX-gitleaks-working-tree.json'))))" 2>/dev/null || echo '?')"
[ "$HISTORY" = 1 ] && printf ", history %s" "$(python3 -c "import json;print(len(json.load(open('$OUT/$PREFIX-gitleaks-history.json'))))" 2>/dev/null || echo '?')"; echo
[ -n "$SLN" ] && printf "  analyzers: %s warnings\n" "$(wc -l < "$OUT/$PREFIX-dotnet-security-analyzers.txt")"
