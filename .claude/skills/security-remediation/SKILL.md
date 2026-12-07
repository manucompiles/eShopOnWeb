---
name: security-remediation
description: Fix a classified security finding in a .NET codebase without changing behaviour. Use for every remediation in a security re-engineering pass - dependency CVEs, hardcoded secrets, auth misconfiguration, container and CI hygiene. One finding group per invocation. Encodes the fix pattern, the proof required, and the commit shape, so remediation is repeatable rather than prompt-by-prompt.
---

# Security remediation (step 4 of the toolkit)

Part of `.claude/TOOLKIT.md`. You are fixing one group of findings from a findings report. The report gives each finding an
ID, a severity, a CWE, a location and a proposed fix. Your job is to apply the matching pattern
below, prove the finding is closed, prove nothing else changed, and leave a commit a reviewer
can follow without you in the room.

## Rules

1. **One finding group, one commit.** If the plan groups D-01 and D-02, fix both and stop.
   Do not fold in anything you noticed on the way; record it in the log as a new finding.
2. **Behaviour is frozen.** The functional contract of the application does not change.
   Tests that passed before must pass after, with the same count. If a fix forces a
   behavioural change (for example a seeded account no longer exists by default), the change
   must be confined to configuration, documented in the log, and test configuration must
   restore the old behaviour for the test run.
3. **Smallest correct change.** Prefer removing a dependency over upgrading it when it is
   barely used. Prefer a patch bump over a major bump. Never cross a framework major version
   in a security pass; that is a separate upgrade exercise with its own risk.
4. **Prove it with the tool that found it.** A dependency finding is closed when the
   vulnerability scanner no longer lists the package. A code finding is closed when the
   analyzer rule no longer fires. A secret is closed when the secret scanner is clean. Say
   which command you ran and paste the relevant line.
5. **Secrets never move from code into a committed file.** They move into configuration keys
   whose values come from user secrets, environment variables or a vault. Startup must fail
   loudly when a required secret is missing. Test projects supply test values through their
   own test configuration, never through the production appsettings.
6. **No hand edits.** Every change to the tree is made by you, the agent, with the user
   reviewing the diff. Say so in the log entry.
7. **Commit only when asked.** Stage the change, write the message, show both, wait.

## Workflow

```
read finding  ->  locate code  ->  pick pattern  ->  apply  ->  dotnet build
  ->  targeted tests  ->  targeted rescan  ->  log entry  ->  stage + message  ->  stop
```

Targeted tests means the test project(s) that cover the touched code. The full suite runs once
at the end of the pass, not after every commit.

## Patterns

Each pattern: how to recognise it, what to do, what not to do, how to prove it.

### P1. Design-time package shipped at runtime
*Recognise:* a scaffolding, code-generation, analyzer or build-tooling package
(`Microsoft.VisualStudio.Web.CodeGeneration.Design`, `*.Analyzers`, `*.Build`, `*.Tools`) is a
plain `PackageReference` with no `PrivateAssets`. Vulnerable packages (NuGet.*, MSBuild,
Roslyn) hang off it in the dependency map.
*Do:* remove the reference if nothing in the build consumes it (`grep` for it outside
`.csproj` and `.props`). If it is genuinely needed at build time, keep it with
`PrivateAssets="all"` and `ExcludeAssets="runtime"`.
*Don't:* bump its version to chase the transitive CVE. The package has no business in the
output.
*Prove:* `dotnet list <sln> package --vulnerable --include-transitive` no longer lists the chain.
`dotnet build` succeeds.

### P2. Outdated framework-family pin
*Recognise:* ASP.NET Core, EF Core or `Microsoft.Extensions.*` packages pinned at an early
patch (`8.0.2`) with advisories fixed in a later patch of the same major. In central package
management this is usually one variable (`AspNetVersion`, `EntityFrameworkCoreVersion`).
*Do:* move the variable to the latest patch of the same major. Check NuGet for the real
latest with `scripts/nuget-latest.sh --major <n> <package>`, do not guess. Bump sibling
pins that share the family so versions stay aligned.
*Don't:* jump to the next major. Don't bump unrelated packages "while you are there".
*Prove:* vulnerability scan clean for those packages; full test suite green.

### P3. Barely-used dependency whose fix is a major version away
*Recognise:* the only patched version is a major bump with breaking API or licence changes,
and the code uses the library in a handful of trivial call sites.
*Do:* remove the library. Replace call sites with explicit code. Delete dead references in
projects that import it but never call it.
*Don't:* take a breaking major bump plus a licence decision to keep three lines of
convenience.
*Prove:* scanner no longer lists it; the tests covering the call sites pass unchanged.

### P4. Hardcoded secret in source
*Recognise:* a `const` or literal that is a signing key, API key, password or connection
string. Often decorated with a `TODO`.
*Do:* introduce a configuration key under a clear section (`Jwt:SigningKey`). Read it at
startup. Validate it (present, minimum length) and throw with a plain message if invalid.
Document the key in the README and the setup guide. Development values go in user secrets;
test values go in the test project's configuration (`appsettings.test.json` or
`WebApplicationFactory` configuration overrides).
*Don't:* put a real value in any committed `appsettings*.json`. Don't fall back to a default
when the key is missing.
*Prove:* the constant is gone; `gitleaks detect --no-git` is clean; tests that exercise the
secret pass with the test value.

### P5. Default seeded credentials
*Recognise:* a seeder creates a privileged account with a constant password on startup.
*Do:* drive the seeder from configuration (`Seed:AdminEmail`, `Seed:AdminPassword`). Seed
only when both are set. Test configuration sets them so login tests still work. Log a single
information line when seeding is skipped.
*Don't:* keep the constant as a fallback. Don't seed privileged accounts outside Development
unless explicitly configured.
*Prove:* constant gone; functional tests that log in pass with test-configured credentials.

### P6. Committed key material or credential file
*Recognise:* `key-*.xml`, `*.pfx`, `*.pem`, `id_rsa`, `.env` with values, found by a secret
scanner in the working tree.
*Do:* delete the file. Add an ignore pattern. Check whether the code loads it; if it does,
move loading to a path outside the repository. Note the commit that introduced it so the
history exposure is recorded.
*Don't:* rewrite upstream history in a fork; record it instead.
*Prove:* `gitleaks detect --no-git` clean.

### P7. Token validation switched off
*Recognise:* `ValidateIssuer = false`, `ValidateAudience = false`, `ValidateLifetime = false`,
`RequireHttpsMetadata = false` (CA5404, CA5405).
*Do:* set issuer and audience from configuration on both the issuing and validating side.
Turn validation on. `RequireHttpsMetadata = !env.IsDevelopment()`.
*Don't:* turn on validation without putting the claims in the issued token; every login will
fail.
*Prove:* CA5404 no longer fires; API auth tests pass.

### P8. Debug surfaces gated on a non-development environment name
*Recognise:* `IsDevelopment() || EnvironmentName == "Docker"` (or "Staging", "Local") guarding
developer exception pages, migrations endpoints, service listings, Swagger.
*Do:* gate on `IsDevelopment()` only. If a developer wants those surfaces in a container,
they set `ASPNETCORE_ENVIRONMENT=Development` for that container.
*Prove:* Semgrep `stacktrace-disclosure` gone; functional tests pass.

### P9. Exception detail returned to clients
*Recognise:* middleware or filter writing `ex.Message` or `ex.ToString()` into a 500 response.
*Do:* return a fixed message. Log the exception server-side. Keep intentional, typed error
responses (409 with a domain message) as they are.
*Prove:* read the diff; functional tests pass.

### P10. Container runs as root
*Recognise:* Dockerfile runtime stage with no `USER` (Trivy DS-0002).
*Do:* `USER app` after the final `COPY`, for `mcr.microsoft.com/dotnet/aspnet:8.0` and later
which ship that user. Confirm the listening port is above 1024 (`ASPNETCORE_URLS`,
`ASPNETCORE_HTTP_PORTS`).
*Don't:* create a custom user when the base image already provides one.
*Prove:* Trivy misconfig scan clean for DS-0002.

### P11. Credentials in compose or environment-specific appsettings
*Recognise:* `SA_PASSWORD=...`, `Password=...` in `docker-compose*.yml` or
`appsettings.<Env>.json`.
*Do:* `${VAR}` substitution in compose from a git-ignored `.env`; commit `.env.example` with
placeholders; connection strings in the env-specific appsettings take the password from the
same variable. README gains one line on copying the example.
*Prove:* `grep` for the literal returns nothing; compose config renders.

### P12. Mutable CI action references
*Recognise:* `uses: owner/action@v1` style tags, especially retired majors.
*Do:* pin to a full commit SHA with the version in a trailing comment. Remove workflows that
cannot run in this repository (organisation-internal tooling).
*Prove:* Semgrep `github-actions-mutable-action-tag` gone.

### When no pattern fits

The catalogue is a record of what has been met so far, not a limit. If a finding matches no
pattern: apply the rules above (smallest correct change, behaviour frozen, prove it with the
tool that found it, log it), fix it, and add the new pattern to this file in the same commit,
in the same shape: recognise, do, don't, prove. The next repository then starts with one more.

## Verification commands

`<solution>` is the solution file named in the repository's `CLAUDE.md` project facts.

```
dotnet list <solution> package --vulnerable --include-transitive
dotnet build <solution> --no-restore --no-incremental -p:AnalysisLevel=latest-all -p:AnalysisModeSecurity=All
dotnet test <solution> --no-restore
docker run --rm -v "$PWD":/src:ro aquasec/trivy:latest fs --scanners vuln,secret,misconfig --skip-dirs /src/**/bin --skip-dirs /src/**/obj /src
docker run --rm -v "$PWD":/src:ro semgrep/semgrep:latest semgrep scan --config p/csharp --config p/owasp-top-ten --config p/security-audit --config p/secrets --exclude '**/bin/**' --exclude '**/obj/**' --metrics off /src
docker run --rm -v "$PWD":/src:ro zricethezav/gitleaks:latest detect --source /src --no-git --no-banner --exit-code 0
```

## Log entry

Append to `docs/security-review/03-remediation-log.md`:

```
### <IDs> - <one line>
Pattern: P<n>
Changed: <files>
Why this shape: <one or two sentences>
Verified: <command> -> <relevant output line>
Tests: <project> <passed>/<total>
Behaviour: unchanged | changed in configuration only: <what, and how tests restore it>
```

## Commit message

```
fix(security): <what changed, plain words> (<IDs>; <CWE list>)

<Which finding, one sentence.>
<What the change is and why this shape, two or three sentences.>
<Verification: command and result.>
```

Conventional prefix, no trailers, no tool attribution, no em dashes.

## Files

- `scripts/nuget-latest.sh` - latest stable version of a package, optionally within a major
