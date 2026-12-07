# <Project> - Closure

Step 5. The full scan set from `02-findings.md` was re-run on the finished branch and the complete
test suite executed. Raw output: `evidence/03-final-*`, to compare with `evidence/01-baseline-*`.

## Before and after
<table: measure, baseline, final, evidence files. Rows: vulnerable packages, analyzers, Semgrep, Trivy misconfig, Trivy deps, gitleaks, secrets in source (manual), tests>

## Finding by finding
<table: ID, Sev, title, status (Closed / Accepted / Recorded), commit. Then one line: closed x of y per severity; open by choice with IDs.>

## Behaviour
<test counts before and after. Any configuration-level differences, stated plainly. Anything removed from an environment on purpose, named as the fix it is.>

## How the work was done
<who directed, who typed, through which skill; where the per-commit log is; what went wrong, recorded not smoothed>

## Reproducing the verification
<copy-pasteable commands on the branch; then "check out main and run the same" for the baseline>
