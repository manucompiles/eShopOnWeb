---
name: security-classify
description: Step 3 of the security re-engineering toolkit. Turn raw scanner output and manual-read notes into a findings report - stable IDs, severity, CWE and OWASP Top 10 mapping with advisory data fetched from the GitHub Advisory Database, and a remediation plan grouped into commits. Use after security-scan; ends by listing the decisions the human must make before any fix.
---

# Security classify (step 3)

Produce `docs/security-review/02-findings.md`. Change nothing in the codebase. Stop when the
human has made the decisions the report asks for.

## Procedure

1. **Merge** the raw list from step 2 across sources. One finding per root cause, not per
   tool hit or per project: a vulnerable transitive package reported in six projects is one
   finding with six occurrences.
2. **Advisory data.** Run `scripts/advisories.sh <docs>/evidence/02-advisories.tsv --from-scan <evidence>/01-baseline-vulnerable-packages.txt`.
   For every GHSA id it writes CVE, severity, CVSS, CWE ids and the first patched version per
   affected range, from the GitHub Advisory Database. Use these; do not quote severities or
   patched versions from memory.
3. **Assign IDs**: `D-` dependency, `S-` secret, `C-` code, `I-` infrastructure and CI.
   Numbered in the order they appear in the report. IDs are stable from here on; commits and
   log entries refer to them.
4. **Severity.** Dependency findings take the advisory's severity. For everything else state
   a severity and the reason next to it, using the guide below. Where tools over-report or
   disagree, say so and say why you landed where you did.
5. **CWE and OWASP.** Dependencies: CWE from the advisory. Others: the most specific CWE that
   names the weakness (table below for the common ones), and the OWASP Top 10 2021 category.
6. **Write the report** from `templates/02-findings.md`: how the scan was run, summary counts,
   one section per category with a table, then the remediation plan.
7. **Remediation plan.** Group findings into commits with one purpose each. Removals first
   (they shrink the graph), then version bumps, then secrets, then code, then infrastructure,
   then CI. Name the verifying tool per group.
8. **Stop and ask.** List the decisions only the human can make, each with the options and
   your recommendation. Typical ones: remove a barely-used library or upgrade across a major
   or licence change; which Lows to accept; whether anything that fails startup when
   unconfigured is acceptable; whether to stay on the current framework major (default yes).

## Severity guide for non-dependency findings

- **Critical**: exploitable now, remotely, without credentials, with full compromise or data
  loss. Rare in this class of finding.
- **High**: a secret or key in the tree that is live, or that lets anyone with read access
  mint credentials; authentication checks disabled; processes running as root in a
  deployable image; anything an attacker can use without a precondition.
- **Medium**: exposure that needs a precondition (a specific environment, local network,
  an authenticated user) or leaks information rather than access; credentials that only
  apply to local tooling.
- **Low**: hygiene with no direct exploit path; misplaced configuration with safe defaults;
  missing hardening; analyzer noise you are keeping as a record.
- **Info**: cannot be acted on in this repository (upstream history), recorded so it is not
  rediscovered.

State what lowers a finding: expired key, not loaded by code, environment not deployed.

## Common CWE and OWASP mappings

| Finding | CWE | OWASP 2021 |
|---|---|---|
| Hardcoded key or password in source | CWE-798, CWE-321 | A07, A02 |
| Default credentials seeded at startup | CWE-798, CWE-1392, CWE-259 | A07 |
| Password in configuration file or compose | CWE-260, CWE-798 | A05 |
| Committed key material (cleartext) | CWE-321, CWE-312 | A02 |
| Token validation disabled | CWE-287, CWE-1390 | A07 |
| Error message or stack trace to client | CWE-209, CWE-215 | A05 |
| Debug surface in non-development environment | CWE-215, CWE-489 | A05 |
| Misplaced or permissive AllowedHosts | CWE-644 | A05 |
| Container runs as root | CWE-250, CWE-269 | A05, A04 |
| Mutable CI action reference | CWE-1357, CWE-353 | A08 |
| Design-time package shipped at runtime (the chain's advisory applies) | advisory's CWE | A06 |

## Files

- `scripts/advisories.sh` - GHSA ids to CVE, severity, CVSS, CWE, patched versions (TSV), via `gh api`
- `templates/02-findings.md` - report skeleton
