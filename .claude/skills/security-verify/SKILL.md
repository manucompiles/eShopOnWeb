---
name: security-verify
description: Step 5 of the security re-engineering toolkit. Re-run every scanner from the findings pass and the full test suite on the finished branch, compare with the baseline, and write the closure document with a before-and-after table and a finding-by-finding status. Use after the last remediation commit; ends by asking for the go to push.
---

# Security verify (step 5)

Produce `docs/security-review/evidence/03-final-*` and `docs/security-review/04-closure.md`.
Change nothing in the codebase. Stop when the human has seen the before-and-after numbers and
said whether to push.

## Procedure

1. Run `scripts/capture-final.sh <repo-root> <solution> <docs>/evidence`. It re-runs the
   baseline capture (vulnerability audit per project, outdated, full tests) and the scanner set
   (Trivy, Semgrep, gitleaks working tree, .NET analyzers) with the `03-final-` prefix. Same
   commands as steps 1 and 2, so the files compare line for line.
2. **Compare.** For each source: baseline number, final number. The test count must be equal.
   Vulnerability audit must report no vulnerable packages in every project. Anything still
   reported must be in the findings report as accepted, with its reason; if it is not, it goes
   back to step 4.
3. **Write the closure** from `templates/04-closure.md`: before-and-after table, finding by
   finding status with the closing commit, what is open by choice, what changed in behaviour
   (expected: nothing beyond configuration, stated plainly), how the work was done, how to
   reproduce the verification.
4. **Stop.** Show the table. Ask whether to push. Do not push on your own.

## What good looks like

- Every row in the finding-by-finding table has a status and either a commit or a reason.
- The test line reads "<n> passed, 0 failed" twice, with the same n.
- The reproduce section is copy-pasteable and includes the baseline (`git checkout main`).
- Open items are the same ones the findings report said would be open.

## Files

- `scripts/capture-final.sh` - baseline capture and scanner set with the `03-final-` prefix
- `templates/04-closure.md` - document skeleton
