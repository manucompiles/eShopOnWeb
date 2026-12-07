# eShopOnWeb - Security Findings

Steps 2 and 3 of the security re-engineering exercise: identify vulnerabilities across code,
dependencies, secrets and configuration, then classify each by severity with CWE and OWASP Top
10 (2021) mapping. Baseline commit `4da8212`. Nothing has been fixed yet; the remediation plan
is at the end.

## How the scan was run

Five automated sources, the advisory database for the metadata on each advisory, and a manual
read, all against the unmodified tree. Raw output is in
[evidence/](evidence/) with a `02-` prefix.

| Source | Covers | Evidence |
|---|---|---|
| `dotnet list package --vulnerable --include-transitive` | dependencies, incl. transitive | `01-baseline-vulnerable-packages.txt` |
| GitHub Advisory Database (`gh api /advisories/{id}`) | CVE, CVSS, CWE and first patched version for each advisory | `02-advisories.tsv` |
| .NET security code analyzers (`AnalysisLevel=latest-all`, `CA2xxx/CA3xxx/CA5xxx`) | code | `02-dotnet-security-analyzers.txt` |
| Semgrep (`p/csharp`, `p/owasp-top-ten`, `p/security-audit`, `p/secrets`) | code, CI, Dockerfiles | `02-semgrep.txt` |
| Trivy (`fs --scanners vuln,secret,misconfig`) | dependencies, secrets, Dockerfiles | `02-trivy.txt` |
| gitleaks (working tree, then all 825 commits) | secrets | `02-gitleaks-*.json` |
| Manual review of startup, auth, seeding, configuration and compose files | everything the tools cannot judge | section 6 of `01-codebase-overview.md` |

Scanners were run from their official Docker images; nothing was installed on the host and
nothing in the repository was changed to run them.

Severity for dependency findings is taken from the advisory. Severity for code, secret and
configuration findings is my assessment, following CVSS reasoning, with the justification stated
inline. Where tools disagreed or over-reported, the reasoning is given.

## Summary

| Severity | Count | IDs |
|---|---|---|
| Critical | 1 | D-01 |
| High | 11 | D-02, D-03, D-04, D-05, D-06, D-07, S-01, S-02, S-03, C-01, I-01 |
| Medium | 5 | D-08, S-04, C-02, C-03, I-03 |
| Low | 6 | D-09, C-04, C-05, C-06, I-02, I-04 |
| Informational | 1 | S-05 |

Every Critical and High will be fixed. The Mediums and the Lows that are one-line, zero-risk
changes will be fixed in the same pass. Anything deliberately left alone is marked as such.

## 1. Dependencies

Nine distinct vulnerable packages, 13 advisories. The dependency map in
`01-codebase-overview.md` section 5 shows how each arrives. Three root causes explain all of them:
a design-time scaffolding package shipped at runtime, EF Core and ASP.NET Core pinned at the
8.0.2 patch level from February 2024, and an AutoMapper major version that has since been
superseded.

| ID | Sev | Package (resolved) | Advisory | CVSS | CWE | OWASP | Reaches runtime via | Fix |
|---|---|---|---|---|---|---|---|---|
| D-01 | **Critical** | NuGet.Packaging 6.3.1 | CVE-2024-0057 / GHSA-68w7-72jg-6qpp | 9.1 | CWE-295 (certificate validation bypass) | A06, A02 | `Microsoft.VisualStudio.Web.CodeGeneration.Design` in Web and PublicApi | Remove the scaffolding reference. It is a Visual Studio design-time tool, nothing in the build uses it, and it should never have shipped. |
| D-02 | High | NuGet.Common 6.3.1, NuGet.Protocol 6.3.1 | CVE-2023-29337 / GHSA-6qmf-mmc7-6c2p | 7.1 | CWE-367 (TOCTOU) | A06 | same as D-01 | same as D-01 |
| D-03 | High | System.Text.Json 8.0.3 | CVE-2024-30105 / GHSA-hh2w-p6rv-4g7w; CVE-2024-43485 / GHSA-8g4q-xg66-9fp4 | 7.5, 7.5 | CWE-400, CWE-407 (DoS) | A06 | direct in ApplicationCore; Azure.Identity; EF Tools; scaffolding | Bump to 8.0.6 (patched in 8.0.4 and 8.0.5). |
| D-04 | High | Microsoft.Extensions.Caching.Memory 8.0.0 | CVE-2024-43483 / GHSA-qj66-m88j-hmgj | 7.5 | CWE-407 (DoS) | A06 | every EF Core 8.0.2 package | Bump EF Core to 8.0.34; it carries Caching.Memory 8.0.1. |
| D-05 | High | System.Formats.Asn1 5.0.0 | CVE-2024-38095 / GHSA-447r-wph3-92pm | 7.5 | CWE-20 (input validation, DoS) | A06 | Microsoft.Data.SqlClient under EF SqlServer 8.0.2; also the scaffolding chain | D-01 plus the EF bump. Verify after; pin 8.0.1 explicitly if a path remains. |
| D-06 | High | Microsoft.AspNetCore.Components.WebAssembly.Server 8.0.2 | CVE-2026-96230 / GHSA-qjpx-jqm5-h2c4 | 8.8 | CWE-79 (XSS) | A03 | direct in Web | Bump ASP.NET Core packages to 8.0.34 (patched in 8.0.32). |
| D-07 | High | AutoMapper 12.0.1 | CVE-2026-32933, CVE-2026-128081, CVE-2026-128082 / GHSA-rvv3-g6hj-g44x, GHSA-gpwp-5797-mjff, GHSA-6vhm-j9h7-f9gh | 7.5 each | CWE-674 (uncontrolled recursion) | A06 | `AutoMapper.Extensions.Microsoft.DependencyInjection 12.0.1` in Web (unused) and PublicApi (three `CreateMap` lines, three endpoints) | See note below. |
| D-08 | Medium | Azure.Identity 1.10.4 | CVE-2024-29992 / GHSA-wvxc-855f-jvrv; CVE-2024-35255 / GHSA-m5vv-6r4h-3vj9 | 5.5, 5.5 | CWE-522, CWE-362 | A07, A02 | direct in Web; Microsoft.Data.SqlClient | Bump to 1.21.0. |
| D-09 | Low | Microsoft.Identity.Client 4.56.0 | CVE-2024-27086 / GHSA-x674-v45j-fwxw (plus CVE-2024-35255, Medium) | 3.9 | CWE-863, CWE-926 | A01 | Azure.Identity; Microsoft.Data.SqlClient | Follows from D-08 and the EF bump. Verify. |

**Note on D-07 (AutoMapper).** The patched versions are 15.1.4 and 16.3.0. Getting there from
12.0.1 crosses two breaking changes: version 13 folded the DI extensions package into the main
package and changed the registration API, and version 15 moved to a commercial licence (free
below a revenue threshold, a licence key otherwise). The library is used for exactly three
entity-to-DTO mappings, all flat property copies. Pulling in a licence discussion for three
assignments is poor value. Recommendation: remove AutoMapper, replace the three `CreateMap`
calls with explicit mapping methods, and drop the dead reference in Web. The 15 PublicApi
integration tests cover all three endpoints. The alternative (upgrade to 15.1.4 and accept the
licence) is a legitimate choice if the organisation already holds an AutoMapper licence.

Trivy's dependency view only reads the direct pins in `Directory.Packages.props`, so it reports
four of these advisories. The NuGet scan with `--include-transitive` is the authoritative list.

Framework upgrade (net8.0 to net9.0 or net10.0) is out of scope. .NET 8 is supported until
November 2026 and all fixes above are available within the 8.0.x line.

## 2. Secrets

| ID | Sev | Finding | Location | CWE | OWASP | Fix |
|---|---|---|---|---|---|---|
| S-01 | High | **Committed ASP.NET Core Data Protection master key.** An unencrypted AES-256-CBC / HMACSHA256 key ring file. Added 2021-12-01 in commit `13fed89`. Found by gitleaks (`generic-api-key`), confirmed by reading it. | `src/Web/key-768c1632-cf7b-41a9-bb7a-bff228ae8fba.xml` | CWE-321 (hard-coded cryptographic key), CWE-312 (cleartext storage) | A02 | Delete the file. Add `key-*.xml` to `.gitignore`. |
| S-02 | High | **Hardcoded JWT signing key.** `JWT_SECRET_KEY` is a compile-time constant. It signs every API token and validates every incoming one. Anyone with read access to the source can mint an Administrators token for the PublicApi. The constant carries a `TODO: Change this to an environment variable`. | `src/ApplicationCore/Constants/AuthorizationConstants.cs`; used in `Infrastructure/Identity/IdentityTokenClaimService.cs` and `PublicApi/Program.cs` | CWE-798 (hard-coded credentials), CWE-321 | A07, A02 | Read the key from configuration. Fail at startup if it is missing or shorter than 32 bytes. User secrets for development, environment variable or Key Vault elsewhere. Test projects supply their own key through test configuration. |
| S-03 | High | **Hardcoded default password seeded for the admin account.** `DEFAULT_PASSWORD = "Pass@word1"` is assigned to `admin@microsoft.com` (Administrators role) and `demouser@microsoft.com` on every start of both Web and PublicApi, in every environment including production. Carries a `TODO: Don't use this in production`. | `AuthorizationConstants.cs`; `Infrastructure/Identity/AppIdentityDbContextSeed.cs` | CWE-798, CWE-1392 (default credentials), CWE-259 | A07 | Read seed credentials from configuration. Seed only when they are configured. Test configuration supplies them for the functional tests that log in. |
| S-04 | Medium | **SQL Server `sa` password in clear text**, in two appsettings files and in `docker-compose.yml`. Medium rather than High because it only applies to the local `docker-compose` setup; the production path reads connection strings from Key Vault. Not caught by Trivy or gitleaks; found by reading. | `src/Web/appsettings.Docker.json`, `src/PublicApi/appsettings.Docker.json`, `docker-compose.yml` | CWE-260 (password in configuration file), CWE-798 | A05 | Move the password to a git-ignored `.env` read by compose, with a committed `.env.example`. Have the Docker connection strings take the password from the environment. |
| S-05 | Info | **Secrets in git history only.** gitleaks found a second Data Protection key file (`key-196cd475-...xml`, commit `c05dc8bb`) and a 15-character value in `src/Web/appsettings.json` at commit `c7831749`. Both were removed from the tree in later upstream commits. | history | CWE-312 | A02 | Cannot be fixed without rewriting upstream history, which is out of scope. The key is years expired. Recorded so nobody rediscovers it and treats it as live. |

S-01 justification for High rather than Critical: the key expired on 2022-03-01 and the current
code configures no key persistence, so the default key ring lives outside the repository and this
file is never loaded. There is no live forgery path. It is still real key material in a public
repository and the fix is trivial.

## 3. Code

| ID | Sev | Finding | Location | Source | CWE | OWASP | Fix |
|---|---|---|---|---|---|---|---|
| C-01 | High | **JWT validation disables issuer and audience checks** and does not require HTTPS metadata. Combined with S-02, any token signed with the shared key is accepted regardless of who issued it or for which service. | `src/PublicApi/Program.cs` lines 61 to 69 | CA5404 (twice), manual | CWE-287 (improper authentication), CWE-1390 | A07 | Issue tokens with an issuer and audience from configuration and validate both. `RequireHttpsMetadata = true` outside Development. |
| C-02 | Medium | **Unhandled exception messages returned to API clients.** The global middleware writes `exception.Message` into the 500 response body. | `src/PublicApi/Middleware/ExceptionMiddleware.cs` | manual | CWE-209 (error message information exposure) | A05 | Return a fixed message for unhandled exceptions. Log the exception server-side. Keep the `DuplicateException` 409 path as is since that message is intentional. |
| C-03 | Medium | **Debug surfaces enabled in the `Docker` environment.** Developer exception page, EF migrations endpoint, `/allservices` service dump and WebAssembly debugging are enabled when `ASPNETCORE_ENVIRONMENT` is `Development` **or `Docker`**. `Docker` is the environment the compose deployment runs with, so a container deployment ships with stack traces and a full DI container listing. | `src/Web/Program.cs` lines 169 to 175 | Semgrep `stacktrace-disclosure`, manual | CWE-209, CWE-215 (debug information exposure) | A05 | Gate on `IsDevelopment()` only. Compose can set `ASPNETCORE_ENVIRONMENT=Development` explicitly if a developer wants those surfaces locally. |
| C-04 | Low | **Swagger UI served in all environments.** | `src/PublicApi/Program.cs` | manual | CWE-200 | A05 | Serve under `IsDevelopment()` only. Many teams keep Swagger public on purpose; here it is simply not a decision anyone made. |
| C-05 | Low | **`AllowedHosts` is nested inside the `Logging` section** in both `appsettings.json` files, so it is never read and host filtering is left at the framework default. | `src/Web/appsettings.json`, `src/PublicApi/appsettings.json` | manual | CWE-644 (host header) | A05 | Move it to the root of the file. |
| C-06 | Low | `CA5395` on the `StatusMessage` property of `ManageController`: the analyzer treats the property accessors as action methods without an HTTP verb attribute. ASP.NET Core only routes public methods, not property accessors, so this is a false positive. | `src/Web/Controllers/ManageController.cs` line 44 | CA5395 (twice) | n/a | n/a | No change. Recorded as accepted. |

Nothing injection-shaped was found. Data access goes through EF Core with parameterised queries
throughout; Razor output is encoded by default; no raw SQL, `Html.Raw`, deserialisation of
untrusted input or file path construction from user input was found in `src/`.

## 4. Configuration and infrastructure

| ID | Sev | Finding | Location | Source | CWE | OWASP | Fix |
|---|---|---|---|---|---|---|---|
| I-01 | High | **Containers run as root.** Neither Dockerfile sets a `USER`, so the application process runs as uid 0 inside the container. | `src/Web/Dockerfile`, `src/PublicApi/Dockerfile` | Trivy DS-0002 (High, twice), Semgrep `missing-user-entrypoint` | CWE-250 (unnecessary privileges), CWE-269 | A05, A04 | `USER app` in the runtime stage. The official `mcr.microsoft.com/dotnet/aspnet:8.0` image ships that user, and the compose files already bind port 8080, which is unprivileged. |
| I-02 | Low | No `HEALTHCHECK` instruction in either Dockerfile, although the apps expose `/health`. | both Dockerfiles | Trivy DS-0026 | n/a | n/a | Not fixed in the image: the `aspnet` base image has no `curl`, and adding one for a health probe is more change than it is worth. A compose-level `healthcheck` is the right place and is recommended, not required. |
| I-03 | Medium | **GitHub Actions reference mutable, outdated tags**: `actions/checkout@v2`, `actions/setup-dotnet@v1`, `microsoft/RichCodeNavIndexer@v0.1`. Besides the supply-chain exposure of a floating tag, v1 and v2 run on Node versions GitHub has retired. | `.github/workflows/dotnetcore.yml`, `.github/workflows/richnav.yml` | Semgrep `github-actions-mutable-action-tag` (five) | CWE-1357, CWE-353 | A08 | Pin `checkout` and `setup-dotnet` to current majors by commit SHA. Remove `richnav.yml`: it is a Microsoft-internal code indexer (`environment: internal`) that cannot run from a fork. |
| I-04 | Low | `dependabot.yml` has no update cooldown. Also worth noting: Dependabot was configured for daily NuGet checks, and every finding in section 1 postdates the last upstream commit. Automation only helps a repository that is still merging. | `.github/dependabot.yml` | Semgrep `dependabot-missing-cooldown` | CWE-829 | A08 | Add a 7-day cooldown. |

`docker-compose.yml` was also reviewed by hand (Trivy does not treat it as a config target by
default). Beyond the `sa` password (S-04) nothing else was found: no privileged mode, no host
network, no sensitive host mounts except the read-only HTTPS and user-secrets folders in the
override file, which is the documented pattern.

## 5. Remediation plan

Grouped so that each group is one commit with one clear purpose, each verifiable by the
scanner that found it. Order matters: the two removals go first because they shrink the
dependency graph before the version bumps, which makes the "what changed" in each rescan clean.

| # | Commit scope | Closes | Verified by |
|---|---|---|---|
| 1 | Remove the scaffolding package from Web and PublicApi | D-01, D-02, part of D-03 and D-05 | NuGet scan: `NuGet.*` gone |
| 2 | Remove AutoMapper; explicit DTO mapping; drop dead reference in Web | D-07 | NuGet scan; 15 PublicApi integration tests |
| 3 | Bump ASP.NET Core and EF Core to 8.0.34, System.Text.Json to 8.0.6, Azure.Identity to 1.21.0, Key Vault config extension to 1.5.2 | D-03, D-04, D-05, D-06, D-08, D-09 | NuGet scan: zero vulnerable packages; full test suite |
| 4 | Delete committed Data Protection key; ignore `key-*.xml` | S-01 | gitleaks working tree clean |
| 5 | JWT: signing key, issuer and audience from configuration; fail fast; validate all three; require HTTPS metadata outside Development | S-02, C-01 | CA5404 gone; PublicApi integration tests (auth) |
| 6 | Seed credentials from configuration; no constant password | S-03 | functional tests that log in |
| 7 | Dockerfiles run as non-root; `sa` password to `.env` | I-01, S-04 | Trivy misconfig clean |
| 8 | Environment gating (`IsDevelopment()` only), generic 500 message, Swagger dev-only, `AllowedHosts` to root | C-02, C-03, C-04, C-05 | Semgrep clean; functional tests |
| 9 | Pin Actions to SHAs, remove `richnav.yml`, Dependabot cooldown | I-03, I-04 | Semgrep clean |

Each change is made through the agent using the remediation skill introduced in the next
commit. After the last group, the full scan set from section "How the scan was run" is re-run
and the complete test suite is executed; both outputs are committed as `03-` evidence.

Expected end state: 0 Critical, 0 High, 0 Medium open. Open by choice: C-06 (false positive),
I-02 (recommendation only), S-05 (history).
