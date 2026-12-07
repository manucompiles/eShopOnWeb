# eShopOnWeb - Closure

Step 5 of the security re-engineering exercise: the full scan set from `02-findings.md` was
re-run against the finished branch and the complete test suite was executed. Raw output is in
[evidence/](evidence/) with a `03-final-` prefix, alongside the `01-baseline-` files it should be
compared with.

## Before and after

| Measure | Baseline (`4da8212`) | Final | Evidence |
|---|---|---|---|
| Vulnerable NuGet packages (incl. transitive) | 9 distinct, 13 advisories, 1 Critical + 8 High, in 9 of 10 projects | **0 in all 10 projects** | `01-baseline-vulnerable-packages.txt`, `03-final-vulnerable-packages.txt` |
| .NET security analyzers (CA2xxx/CA3xxx/CA5xxx) | 4 (2 x CA5404, 2 x CA5395) | 2 (CA5395, accepted false positive C-06) | `02-dotnet-security-analyzers.txt`, `03-final-dotnet-security-analyzers.txt` |
| Semgrep (csharp, owasp-top-ten, security-audit, secrets) | 9 | **0** | `02-semgrep.txt`, `03-final-semgrep.txt` |
| Trivy misconfiguration | 2 High (root containers), 2 Low | 0 High, 2 Low (HEALTHCHECK, accepted I-02) | `02-trivy.txt`, `03-final-trivy.txt` |
| Trivy dependency view | 4 advisories | **0** | same |
| gitleaks, working tree | 1 (committed Data Protection key) | **0** | `02-gitleaks-working-tree.json`, `03-final-gitleaks-working-tree.json` |
| Secrets in source (manual) | JWT key, default admin password, sa password x3 | none | `grep` in each log entry |
| Tests | 74 passed, 0 failed | **74 passed, 0 failed** | `01-baseline-tests.txt`, `03-final-tests.txt` |

## Finding by finding

| ID | Sev | Title | Status | Commit |
|---|---|---|---|---|
| D-01 | Critical | NuGet.Packaging 6.3.1 via scaffolding package | Closed | `f12f573` |
| D-02 | High | NuGet.Common / NuGet.Protocol 6.3.1 | Closed | `f12f573` |
| D-03 | High | System.Text.Json 8.0.3 | Closed | `36077cf` |
| D-04 | High | Microsoft.Extensions.Caching.Memory 8.0.0 | Closed | `36077cf` |
| D-05 | High | System.Formats.Asn1 5.0.0 | Closed | `f12f573`, `36077cf` |
| D-06 | High | WebAssembly.Server 8.0.2 (XSS) | Closed | `36077cf` |
| D-07 | High | AutoMapper 12.0.1 | Closed, dependency removed | `6e2f503` |
| D-08 | Medium | Azure.Identity 1.10.4 | Closed | `36077cf` |
| D-09 | Low | Microsoft.Identity.Client 4.56.0 | Closed | `36077cf` |
| S-01 | High | Committed Data Protection key | Closed | `e769f6e` |
| S-02 | High | Hardcoded JWT signing key | Closed | `bc14178` |
| S-03 | High | Default seeded admin password | Closed | `4f8a8e7` |
| S-04 | Medium | sa password in compose and appsettings | Closed | `8908b94` |
| S-05 | Info | Secrets in upstream history | Recorded, not actionable in a fork | n/a |
| C-01 | High | JWT issuer and audience validation off | Closed | `bc14178` |
| C-02 | Medium | Exception messages returned to clients | Closed | `0a45b61` |
| C-03 | Medium | Debug surfaces in Docker environment | Closed | `0a45b61` |
| C-04 | Low | Swagger in all environments | Closed | `0a45b61` |
| C-05 | Low | AllowedHosts misplaced | Closed | `0a45b61` |
| C-06 | Low | CA5395 on a controller property | Accepted, false positive | n/a |
| I-01 | High | Containers run as root | Closed | `8908b94` |
| I-02 | Low | No HEALTHCHECK | Accepted, recommendation only | n/a |
| I-03 | Medium | Mutable CI action tags | Closed | `429b46d` |
| I-04 | Low | Dependabot cooldown | Closed | `429b46d` |

Closed: 1 of 1 Critical, 11 of 11 High, 5 of 5 Medium, 4 of 6 Low. Open by choice: C-06, I-02,
S-05, each with its reason in `02-findings.md`.

## Behaviour

74 tests passed before and 74 pass after, across the same four projects with the same counts.
Two changes are visible outside the test suite and both are configuration, not behaviour:

- `Web` and `PublicApi` refuse to start without `Jwt:SigningKey`, `Jwt:Issuer` and
  `Jwt:Audience`. The README says how to set them.
- The two demonstration accounts are created only when `Seed:DemoUserPassword` and
  `Seed:AdminPassword` are configured.

In the `Docker` environment the developer exception page, migrations endpoint, service listing
and Swagger are no longer served. That is the fix for C-03 and C-04, not a side effect.

## How the work was done

The problem statement forbids manual coding, so every change on this branch was made by the
agent (Claude Code) through the `security-remediation` skill in `.claude/skills/`. After the
run, the other four steps were captured as skills too; `.claude/TOOLKIT.md` is the one-page
process and `.claude/` as a whole is what a second repository would copy. The
direction was mine: which problem statement, which codebase, the rule that `main` stays
upstream, the rule that nothing is committed without my go-ahead, the decision to write the
skill before any fix, and the judgement calls listed in `00-working-notes.md` (AutoMapper
removed rather than upgraded, .NET 8 kept, two Lows accepted, demo accounts made optional). The
log in `03-remediation-log.md` has one entry per commit stating the pattern applied, why the fix
has the shape it has, the command that proved it and the test result. Two things did not go to
plan and are recorded there rather than smoothed over: the first attempt at injecting test
configuration ran after `Program` had read it and failed all functional tests until it was
moved to host settings, and a `git add` with a stale pathspec produced a commit that had to be
amended before push.

## Reproducing the verification

From the repository root on the `security-reengineering` branch:

```
dotnet restore eShopOnWeb.sln
for p in src/*/*.csproj tests/*/*.csproj; do dotnet list "$p" package --vulnerable --include-transitive; done
dotnet test eShopOnWeb.sln
dotnet build eShopOnWeb.sln --no-incremental -p:AnalysisLevel=latest-all -p:AnalysisModeSecurity=All
docker run --rm -v "$PWD":/src:ro aquasec/trivy:latest fs --scanners vuln,secret,misconfig --skip-dirs /src/**/bin --skip-dirs /src/**/obj /src
docker run --rm -v "$PWD":/src:ro semgrep/semgrep:latest semgrep scan --config p/csharp --config p/owasp-top-ten --config p/security-audit --config p/secrets --exclude '**/bin/**' --exclude '**/obj/**' --exclude 'docs/**' --metrics off /src
docker run --rm -v "$PWD":/src:ro zricethezav/gitleaks:latest detect --source /src --config /src/.gitleaks.toml --no-git --no-banner
```

Check out `main` and run the same commands to reproduce the baseline.

The toolkit does the same in one command:
`.claude/skills/security-verify/scripts/capture-final.sh . eShopOnWeb.sln docs/security-review/evidence`
(see `.claude/TOOLKIT.md`).
