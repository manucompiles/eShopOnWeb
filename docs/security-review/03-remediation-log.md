# eShopOnWeb - Remediation Log

Step 4 of the security re-engineering exercise. One entry per fix commit, in the order the
commits were made. Every change was made by the agent (Claude Code) through the
`security-remediation` skill, on my instruction, one finding group at a time; each diff and commit
message was shown before the commit and I stepped in where something needed changing. Pattern numbers refer to
the skill. Finding IDs refer to `02-findings.md`.

Baseline to beat: 74 tests passing, 1 Critical, 8 High vulnerable packages (9 distinct),
11 High findings in total.

### D-01, D-02 - Remove the scaffolding package that shipped the NuGet client at runtime
Pattern: P1
Changed: `src/Web/Web.csproj`, `src/PublicApi/PublicApi.csproj`, `Directory.Packages.props`
Why this shape: `Microsoft.VisualStudio.Web.CodeGeneration.Design` is a Visual Studio scaffolding tool. Nothing in the build or source referenced it (grep across `.props`, `.targets`, `.json`, `.yml`, `.cs` found only its own pin). Removing it is smaller and more honest than marking it private, and it takes `Microsoft.DotNet.Scaffolding.Shared`, `NuGet.ProjectModel`, `NuGet.DependencyResolver.Core`, `NuGet.Protocol`, `NuGet.Packaging`, `NuGet.Common`, MSBuild and Roslyn out of the published output with it.
Verified: `dotnet list eShopOnWeb.sln package --vulnerable --include-transitive` -> no `NuGet.*` entries in any project (was Critical + 2 High in 5 projects). `dotnet build` -> 0 errors.
Tests: FunctionalTests 12/12
Behaviour: unchanged

### D-07 - Remove AutoMapper, map the three catalog DTOs explicitly
Pattern: P3
Changed: `src/PublicApi/CatalogDtoMappings.cs` (new), `src/PublicApi/MappingProfile.cs` (deleted), the three list endpoints under `src/PublicApi/*Endpoints/`, `src/PublicApi/Program.cs`, `src/PublicApi/PublicApi.csproj`, `src/Web/Web.csproj`, `Directory.Packages.props`
Why this shape: the only patched AutoMapper versions are 15.1.4 and 16.3.0. Reaching them from 12.0.1 means the v13 package consolidation (API change) and the v15 licence change. The code had three `CreateMap` lines doing flat property copies, two of them with a single rename. Three extension methods replace them exactly. Web referenced the package and never used it; that reference is gone too. The endpoints lose a constructor dependency and nothing else.
Verified: `dotnet list eShopOnWeb.sln package --vulnerable --include-transitive` -> AutoMapper absent (was High x3 in 4 projects). `dotnet build` -> 0 errors.
Tests: PublicApiIntegrationTests 15/15, FunctionalTests 12/12
Behaviour: unchanged

### D-03, D-04, D-05, D-06, D-08, D-09 - Patch-level bumps within .NET 8
Pattern: P2
Changed: `Directory.Packages.props` only
Why this shape: all remaining dependency findings were fixed in later patches of the same majors the project already used. Central package management made this six variable or version edits: `AspNetVersion` 8.0.2 -> 8.0.34, `EntityFramworkCoreVersion` 8.0.2 -> 8.0.34, `SystemExtensionVersion` 8.0.0 -> 8.0.1, `System.Text.Json` 8.0.3 -> 8.0.6, `Azure.Identity` 1.10.4 -> 1.21.0, `Azure.Extensions.AspNetCore.Configuration.Secrets` 1.3.1 -> 1.5.2. One coupling surfaced: `JwtBearer 8.0.34` requires `System.IdentityModel.Tokens.Jwt >= 7.7.3`, and NuGet refuses a downgrade from the 7.3.1 pin, so that pin moved to 7.7.3 (same major). The `SystemExtensionVersion` bump was needed because BlazorAdmin, which has no direct `System.Text.Json` reference, was still resolving 8.0.0 through `System.Net.Http.Json`. Latest versions were taken from the NuGet flat-container index, not guessed. No framework major change.
Resolved after: System.Formats.Asn1 8.0.2, Microsoft.Extensions.Caching.Memory 8.0.1, WebAssembly.Server 8.0.34, Azure.Identity 1.21.0, Microsoft.Identity.Client 4.84.2, Microsoft.Data.SqlClient 5.1.9, EF Core 8.0.34.
Verified: `dotnet list <project> package --vulnerable --include-transitive` for each of the 10 projects -> "has no vulnerable packages" for all 10 (was 9 distinct packages, 13 advisories). `dotnet build` -> 0 errors.
Tests: full suite 74/74 (UnitTests 44, IntegrationTests 3, FunctionalTests 12, PublicApiIntegrationTests 15)
Behaviour: unchanged

### S-01 - Remove the committed Data Protection key ring
Pattern: P6
Changed: `src/Web/key-768c1632-cf7b-41a9-bb7a-bff228ae8fba.xml` (deleted), `.gitignore`, `.gitleaks.toml` (new), `docs/security-review/evidence/02-gitleaks-*.json` (secret fields redacted)
Why this shape: the file is an unencrypted ASP.NET Core Data Protection master key committed in upstream `13fed89` (2021-12-01). Nothing loads it: no `AddDataProtection` or `PersistKeysToFileSystem` call exists, so the default key ring outside the repository is in use, and the key expired 2022-03-01. Deleting it and ignoring `key-*.xml` closes the finding. The first rescan then flagged five strings inside the committed gitleaks evidence files, which quote what the scanner matched. Those fields are now redacted to a 4-character prefix plus length (rule, path, line and commit are kept, so the evidence still shows what was found and where), and `.gitleaks.toml` allowlists the evidence folder so future scans report real findings only. History is upstream's and is not rewritten; the exposure is recorded in S-05.
Verified: `gitleaks detect --no-git --config .gitleaks.toml` -> "no leaks found", 0 findings (was 1 in the working tree).
Tests: not applicable, no code path changed
Behaviour: unchanged

### S-02, C-01 - JWT signing key, issuer and audience from configuration; full token validation
Pattern: P4, P7
Changed: `src/Infrastructure/Identity/JwtSettings.cs` (new), `src/Infrastructure/Identity/IdentityTokenClaimService.cs`, `src/ApplicationCore/Constants/AuthorizationConstants.cs`, `src/PublicApi/Program.cs`, `src/Web/Program.cs`, `README.md`; tests: `tests/PublicApiIntegrationTests/appsettings.test.json`, `TestJwt.cs` and `ApiTokenHelper.cs` in both API test projects, `tests/FunctionalTests/PublicApi/ApiTestFixture.cs`, `tests/FunctionalTests/Web/WebTestFixture.cs`
Why this shape: one `JwtSettings` type reads `Jwt:SigningKey`, `Jwt:Issuer` and `Jwt:Audience` and refuses to start the application if the key is absent or shorter than 32 bytes, with a message that says exactly how to set it. The same instance signs tokens in `IdentityTokenClaimService` and validates them in PublicApi, so issuer and audience cannot drift apart. `ValidateIssuer`, `ValidateAudience` and `ValidateLifetime` are on; `RequireHttpsMetadata` is on outside Development. The unused `AUTH_KEY` constant went with `JWT_SECRET_KEY`. Development values come from user secrets (documented in README), other environments from environment variables or Key Vault, which the Web production path already loads. Test projects carry a clearly named test key: the API integration tests through their existing `appsettings.test.json`, the functional tests through `ConfigureWebHost` + `UseSetting` in the fixtures. First attempt used `ConfigureAppConfiguration` inside `CreateHost`, which runs after `Program` has already read configuration under minimal hosting; all 12 functional tests failed at startup with the new validation message, which is the fail-fast behaviour working as intended. Moved to host settings and they pass.
Verified: `dotnet build -p:AnalysisLevel=latest-all -p:AnalysisModeSecurity=All` -> CA5404 no longer reported (was 2). `gitleaks detect --no-git` -> no leaks. `grep JWT_SECRET_KEY` -> none.
Tests: full suite 74/74
Behaviour: changed in configuration only. The applications now require `Jwt:*` settings to start; tests supply them. Token format and lifetime are unchanged apart from carrying `iss` and `aud`.

### S-03 - Seed account passwords from configuration; no constant password
Pattern: P5
Changed: `src/Infrastructure/Identity/SeedSettings.cs` (new), `src/Infrastructure/Identity/AppIdentityDbContextSeed.cs`, `src/ApplicationCore/Constants/AuthorizationConstants.cs` (deleted, it was empty after this), `src/Web/Program.cs`, `src/PublicApi/Program.cs`, `src/Web/Pages/Admin/Index.cshtml.cs` and `EditCatalogItem.cshtml.cs` (dead `using`), `README.md`; tests: `appsettings.test.json`, `TestSeed.cs` in both API test projects, both functional fixtures, `AuthenticateEndpointTest.cs`, `AuthenticateEndpoint.cs`, and the two Web login tests now read the password from `TestSeed`
Why this shape: `Pass@word1` was a compile-time constant assigned to `admin@microsoft.com` (Administrators) and `demouser@microsoft.com` on every start in every environment. `SeedSettings` reads `Seed:AdminPassword` and `Seed:DemoUserPassword`; each account is created only when its password is configured, otherwise one information log line says it was skipped. The user names stay as named constants on the seeder because they are not secrets and the login page and tests refer to them. Unlike the JWT key this is deliberately not a startup failure: an application without demo accounts is a valid, safer state. Development values go in user secrets (README). Tests configure both passwords through the same test configuration path as the JWT values.
Verified: `grep -rn "Pass@word1\|DEFAULT_PASSWORD" src` -> none. `grep -rn AuthorizationConstants src tests` -> none. `dotnet build` -> 0 errors.
Tests: full suite 74/74
Behaviour: changed in configuration only. Without `Seed:*` values the demo accounts are not created; with them the behaviour is identical to before. Tests supply them.

### I-01, S-04 - Containers run as non-root; compose secrets move to .env
Pattern: P10, P11
Changed: `src/Web/Dockerfile`, `src/PublicApi/Dockerfile`, `docker-compose.yml`, `docker-compose.override.yml`, `src/Web/appsettings.Docker.json`, `src/PublicApi/appsettings.Docker.json`, `.env.example` (new), `.gitignore`, `README.md`
Why this shape: both runtime stages now end with `USER app`, the uid 1654 user the `aspnet:8.0` image ships; the apps already listened on 8080 so nothing else changes. PublicApi's `EXPOSE 80/443` became `EXPOSE 8080` because a non-root process cannot bind those ports and the lines were documentation only. The `sa` password leaves `docker-compose.yml` and both `appsettings.Docker.json` files; compose now reads `SA_PASSWORD` from a git-ignored `.env` and injects the connection strings, and the same file carries the JWT and seed values the previous two fixes introduced, so `docker compose up` keeps working. `${VAR:?message}` makes a missing required value a compose error with instructions rather than a silent default. The connection strings also lose the contradictory `Integrated Security=true` + `Trusted_Connection=false` pair; SQL authentication was what actually happened before and is what is written now. `.env.example` documents every variable.
Verified: Trivy misconfig scan -> DS-0002 (High) gone from both Dockerfiles, only DS-0026 (Low, accepted as I-02) remains. `docker compose --env-file <dummy> config` renders the expected environment; with no env file it fails with "required variable SA_PASSWORD is missing". `grep someThingComplicated` -> none outside the findings evidence.
Tests: not applicable, no code path changed; the Docker environment is not exercised by the test suite
Behaviour: unchanged for the application. `docker compose` now requires a `.env` file.

### C-02, C-03, C-04, C-05 - Debug surfaces, error disclosure, Swagger, AllowedHosts
Pattern: P8, P9
Changed: `src/Web/Program.cs`, `src/PublicApi/Program.cs`, `src/PublicApi/Middleware/ExceptionMiddleware.cs`, `src/Web/appsettings.json`, `src/PublicApi/appsettings.json`
Why this shape: the Web developer exception page, EF migrations endpoint, `/allservices` service dump and WebAssembly debugging were enabled for `Development` or `Docker`; `Docker` is the environment the compose deployment runs with, so a containerised deployment shipped stack traces and a full DI listing. The condition is now `IsDevelopment()` only; a developer who wants those surfaces in a container sets `ASPNETCORE_ENVIRONMENT=Development` for it. Swagger in PublicApi is gated the same way. `ExceptionMiddleware` keeps the intentional 409 path for `DuplicateException` and, for anything else, logs the exception with method, path and trace identifier and answers with a fixed message instead of `exception.Message`. `AllowedHosts` moved from inside `Logging`, where it was never read, to the root of both files with its explicit value. The database selection branch in Web that also tests for `Docker` is untouched: it chooses local SQL over Key Vault and is not a debug surface.
Verified: Semgrep `stacktrace-disclosure` and `missing-user-entrypoint` no longer reported; remaining Semgrep findings are the five CI items and the Dependabot item (next commit). `dotnet build` -> 0 errors.
Tests: full suite 74/74 (functional tests run under `Development`, so the gated middleware is still exercised there)
Behaviour: unchanged in Development and Production. In the `Docker` environment the debug pages and Swagger are no longer served, which is the point.

### I-03, I-04 - CI actions pinned by commit, internal workflow removed, Dependabot cooldown
Pattern: P12
Changed: `.github/workflows/dotnetcore.yml`, `.github/workflows/richnav.yml` (deleted), `.github/dependabot.yml`
Why this shape: `actions/checkout@v2` and `actions/setup-dotnet@v1` were floating tags on retired majors. Both are now pinned to the commit SHA of the current release (checkout v7.0.1, setup-dotnet v6.1.0, resolved through the GitHub API) with the tag in a trailing comment. The deprecated `include-prerelease` input is gone. `richnav.yml` ran Microsoft's internal code indexer (`environment: internal`) and cannot work from a fork, so it is removed rather than pinned. Dependabot gains a 7-day cooldown on NuGet updates and a new `github-actions` ecosystem entry so the SHA pins above are kept current automatically.
Verified: Semgrep full ruleset -> 0 findings (was 6: five `github-actions-mutable-action-tag`, one `dependabot-missing-cooldown`).
Tests: not applicable, no code path changed
Behaviour: unchanged

