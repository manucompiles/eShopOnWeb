---
name: security-scan
description: Step 2 of the security re-engineering toolkit. Find all vulnerabilities in a .NET repository across code, dependencies, secrets and configuration - NuGet vulnerability audit, .NET security analyzers, Semgrep, Trivy, gitleaks over tree and history, plus a manual read of startup and configuration. Use after security-overview and before classifying anything.
---

# Security scan (step 2)

Collect raw findings from every source into `docs/security-review/evidence/02-*`. Classify
nothing here; that is step 3. Change nothing in the codebase. Stop when the human has seen the
raw counts per source.

## Sources

| Source | Covers | How |
|---|---|---|
| NuGet vulnerability audit, transitive | dependencies | already in `01-baseline-vulnerable-packages.txt` from step 1 |
| .NET security code analyzers | code | `scripts/run-scanners.sh` with `--sln`; builds with `AnalysisLevel=latest-all`, `AnalysisModeSecurity=All`, keeps `CA2xxx/CA3xxx/CA5xxx` |
| Semgrep: `p/csharp`, `p/owasp-top-ten`, `p/security-audit`, `p/secrets` | code, CI, Dockerfiles | `scripts/run-scanners.sh` (container) |
| Trivy: `vuln,secret,misconfig` | dependencies, secrets, Dockerfiles | `scripts/run-scanners.sh` (container) |
| gitleaks, working tree and full history | secrets | `scripts/run-scanners.sh` (container) |
| Manual read | everything the tools cannot judge | checklist below |

Scanners run from official containers. Running containers needs the human's permission in the
tool; ask once, up front, and say what will be pulled. Nothing is installed on the host.

## Procedure

1. Run `scripts/run-scanners.sh <repo-root> <docs>/evidence --sln <solution>`. It writes
   `02-trivy.txt`, `02-semgrep.txt`, `02-gitleaks-working-tree.json`, `02-gitleaks-history.json`
   and `02-dotnet-security-analyzers.txt`, strips colour codes, and redacts the `Secret`,
   `Match` and `Line` fields in the gitleaks reports to a 4-character prefix plus length, so
   the evidence files do not re-leak what was found.
2. **Manual read.** Start from section 6 of the overview, then go through the checklist. For
   each item, open the file and note path, line and what it is. This is where the findings the
   scanners miss come from.
3. Build the raw list: one line per candidate with source, location and a one-line description.
   Duplicates across sources are fine; note them, merge in step 3. The list lives in the
   conversation; step 3 carries every item into the findings report with its source recorded
   (`manual` for items from the read), so nothing from this step is lost.
4. **Stop.** Show the counts per source and the manual-read list.

## Manual read checklist

- Startup: anything that reads a constant where it should read configuration. Signing keys,
  passwords, connection strings, API keys. `TODO` comments next to them.
- Token validation: `ValidateIssuer`, `ValidateAudience`, `ValidateLifetime`,
  `RequireHttpsMetadata` set to false. Key length. Token lifetime.
- Seeding: accounts created at startup, with what password, in which environments.
- Environment gating: conditions like `IsDevelopment() || EnvironmentName == "Docker"` around
  developer exception pages, migrations endpoints, service listings, Swagger, debugging.
- Error handling: `exception.Message` or stack traces written to responses.
- `appsettings*.json` per environment: credentials, misplaced keys (`AllowedHosts` inside another
  section), permissive hosts or CORS.
- Compose and Dockerfiles: credentials in `environment:`, `USER`, exposed ports, mounts.
- CI: floating action tags, retired majors, workflows that cannot run in this repository.
- Committed key material: `key-*.xml`, `*.pfx`, `*.pem`, `.env` with values, and whether the
  code loads them.
- `.gitignore`: whether the above would be caught next time.

## Files

- `scripts/run-scanners.sh` - Trivy, Semgrep, gitleaks (tree and history), .NET analyzers; redaction built in
