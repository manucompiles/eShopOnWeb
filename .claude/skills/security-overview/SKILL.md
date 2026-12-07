---
name: security-overview
description: Step 1 of the security re-engineering toolkit. Read a .NET codebase and write the overview a security pass needs - architecture, design, features, dependency map with the chain behind every vulnerable package - and capture the baseline test and scan evidence. Use before any scanning or fixing, on a repository you have not documented yet.
---

# Security overview (step 1)

Produce `docs/security-review/01-codebase-overview.md` and the `01-baseline-*` evidence.
Change nothing in the codebase. Stop when the human has read the overview and confirmed the
baseline numbers.

## Project facts

Read the "Project facts" section of the repository's root `CLAUDE.md`: solution file, build and
test command, docs folder, stack. If the section is missing, ask for those four things, write
the section, and continue. Every later skill reads it.

## Procedure

1. **Inventory.** Solution and project files, target frameworks, direct package references per
   project (`grep Include= *.csproj`), lines of code per project, licence, last commit date,
   CI workflows, Dockerfiles and compose files.
2. **Entry points and trust boundaries.** Startup files (`Program.cs`), authentication and
   authorization setup, `[Authorize]` usage, seeders, every `appsettings*.json`, environment
   gating conditions, exception handling middleware, CORS, Swagger.
3. **Baseline evidence.** Run `scripts/capture-baseline.sh <solution> <docs>/evidence`. It
   restores, runs the vulnerability audit per project with transitive packages, the outdated
   report and the full test suite, and writes `01-baseline-vulnerable-packages.txt`,
   `01-baseline-outdated-packages.txt`, `01-baseline-tests.txt`. Record the test count; it is
   the number to match in step 5.
4. **Dependency chains.** Run `scripts/dep-chains.py --from-scan <evidence>/01-baseline-vulnerable-packages.txt <project>/obj/project.assets.json ...`
   for the deployable projects. It walks each flagged package back to the project-file line
   that pulls it in. Read the chains: the fix for a transitive package is almost always at
   the root reference, not at the package.
5. **Write the overview** from `templates/01-codebase-overview.md`. Keep the "Observations"
   section for things noticed while reading that are not dependency issues (constants that
   look like secrets, validation switched off, debug surfaces gated on non-development
   environments, credentials in config files). They are the starting point for step 2's
   manual read; do not classify them here.
6. **Stop.** Show the human the overview and the baseline counts. Do not run scanners.

## What good looks like

- Every vulnerable package in the baseline appears in the dependency-map table with its chain
  to a root reference.
- The architecture section names which project owns authentication, token issue and
  validation, seeding and configuration loading.
- A reader can tell from the overview alone where secrets and environment gating live.
- No recommendations. Observations only.

## Files

- `scripts/capture-baseline.sh` - restore, vulnerable, outdated, test, into the evidence folder
- `scripts/dep-chains.py` - flagged packages back to the root reference, from `project.assets.json`
- `templates/01-codebase-overview.md` - document skeleton
