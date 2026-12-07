# Working notes - how this exercise was run

This is a post-work summary, written by the agent (Claude Code) from our conversation at my
request and reviewed by me. Where it says "I", the choice or instruction was mine; where it says
"the agent", the agent did the typing. The problem statement forbids manual coding and requires
an agentic workflow, so the agent made every change to the tree.

## The problem statement

Re-engineering: take an existing working codebase (UI and backend) and re-engineer it for
security and quality.

1. Use an agent to document the codebase: architecture, design, features, dependency map.
2. Use an agentic workflow to find all vulnerabilities: code, dependencies, secrets, configuration.
3. Classify them by severity with CWE and OWASP Top 10 mapping.
4. Fix every Critical and High through the agent, no manual coding, driven by a reusable Agent
   Skill that encodes the remediation patterns.
5. Re-run the scan to prove closure and run the functional test suite to prove behaviour is
   unchanged.

The codebase is Microsoft's eShopOnWeb at its last upstream commit `4da8212`: ASP.NET Core 8, EF
Core, a Blazor admin app and a REST API, with four test projects. Step 5 needs an existing test
suite; 74 tests passed at the start, and 74 had to pass at the end.

## Ground rules

This ran as one long conversation with the agent in VS Code, step by step, with a stop after
each step. Rules I set before any work: `main` stays identical to upstream and everything goes
on one branch, presented as a pull request in my own fork; nothing is committed without my
go-ahead; the remediation skill is written before any fix; one finding group per commit, each
proved with the tool that found it; the framework stays on .NET 8.

## Step 1. Document the codebase

I asked for an inventory of the codebase first: projects, target frameworks, packages per
project, entry points, and where authentication, seeding and configuration live. When that came
back I asked three follow-up questions: how the two applications authenticate, where the
connection strings come from in each environment, and what runs at startup. Then I asked for the
starting state to be recorded before anything changed, so the end could be compared with it:
does the solution build, how many tests pass, and which NuGet packages have known
vulnerabilities (the `dotnet list package --vulnerable` report, including packages pulled in
indirectly). That report is what the dependency map in this step works from. 74 tests passed;
that is the number step 5 has to match. These files are the `01-baseline-*` set.

The vulnerability report listed a Critical in `NuGet.Packaging`, and nothing in the solution
references NuGet, so I asked for the dependency map to trace every flagged package back to the
project-file line that pulls it in. The chain ended at a Visual Studio scaffolding package
referenced as a runtime dependency in both apps. Classifying and fixing what the report listed
was left for steps 3 and 4; in this step they were only mapped. While reading startup code for
the inventory the agent flagged a hardcoded JWT signing key, a hardcoded default admin password
and the SQL `sa` password in the Docker settings; I opened each file to confirm them before they
were recorded. I read the finished overview and had it committed as the first change on the
branch.

Output: `01-codebase-overview.md`, `evidence/01-baseline-*`.

## Step 2. Find all vulnerabilities

The dependency side was already covered by the vulnerability report from step 1. For the other
three areas the statement names, code, secrets and configuration, I asked what it would take to
cover them and got a toolset back: the .NET security analyzers, Semgrep with the C#, OWASP Top
10, security-audit and secrets rules, Trivy for dependencies, secrets and Dockerfiles, and
gitleaks. I asked for them to run from their official containers with nothing installed on the
machine, for gitleaks to cover the full history as well as the tree, and I gave the permission
the tool asked for before any container ran.

When the runs finished I asked for the counts per source. Separately I asked for a manual read
of startup, seeding, the configuration files for each environment, compose and CI, because the
three secrets flagged in step 1 had come from reading, not from a tool. Each source found
something the others did not. The vulnerability report found the dependency chains, Trivy the
root containers, gitleaks the committed key file, the analyzers the disabled token validation,
and the manual read the `sa` password.

Output: `02-findings.md` section "How the scan was run", `evidence/02-*`.

## Step 3. Classify

I asked for one findings report: stable IDs, a severity, a CWE and an OWASP category on every
line, and the dependency data pulled from the GitHub Advisory Database rather than quoted from
memory. Twenty-four findings came back. I went through them and made the severity calls that
needed a person: the committed Data Protection key is High rather than Critical because it is
expired and nothing loads it; the debug surfaces enabled for the `Docker` environment are Medium
because that is the environment the compose deployment runs with. Two Lows I accepted as they
are, with the reasons written down: an analyzer false positive on a controller property, and a
missing `HEALTHCHECK`.

After that I asked for the remediation plan, grouped into commits with one purpose each and the
verifying tool named per group.

Output: `02-findings.md` sections 1 to 5, `evidence/02-advisories.tsv`.

## Step 4. Fix through the agent, driven by a skill

Before any fix I asked for the skill. It came back as `.claude/skills/security-remediation/`:
seven rules (one finding group per commit, behaviour frozen, smallest correct change, prove it
with the tool that found it, secrets never move into a committed file, no hand edits, commit
only when asked), a fixed workflow (read the finding, locate, pick a pattern, apply, build,
targeted tests, targeted rescan, log entry, stage and show the message, stop), twelve patterns
each with how to recognise it, what to do, what not to do and how to prove it closed, and the
templates for the log entry and the commit message. I read it and had it committed before the
first fix.

The fixes were done one group at a time, in the order the plan set. For each group the agent
named the pattern, made the change, built, ran the test projects covering the touched code,
re-ran the scanner that had reported the finding, appended the log entry, and showed the diff
and the commit message. I followed each one and stepped in where something needed changing. Nine
fix commits, each with its finding IDs and CWEs in the subject.

Decisions I made during this step:

- Remove AutoMapper rather than upgrade it. The patched versions are behind a major version
and a licence change, and the app used it for three flat property copies.
- Make the demo accounts optional instead of failing startup. The JWT key is different:
nothing works without it, so that one fails fast with instructions.
- Gate debug surfaces on `Development` only, which removes them from `Docker`.
- Redact the scanner's own evidence files when they turned out to quote the secrets they had
found, and allowlist the evidence folder.
- Remove the Microsoft-internal CI workflow rather than pin it; it cannot run from a fork.

Two things went wrong. The first attempt at giving the functional tests their JWT configuration
used `ConfigureAppConfiguration` inside the test host's `CreateHost`, which under minimal
hosting runs after `Program` has read configuration; all twelve functional tests failed at
startup with the new fail-fast message, and the injection was moved to host settings in
`ConfigureWebHost`. And one commit went in with only part of its files staged because a `git
add` aborted on a path that no longer existed; it was amended before push.

Output: `03-remediation-log.md` (one entry per commit), the nine `fix(security):` commits,
`.claude/skills/security-remediation/SKILL.md`.

## Step 5. Prove closure and unchanged behaviour

I asked for the same scanners and the same test command to be run again, so that the output
files compare directly with the baseline. No vulnerable packages in any of the ten projects;
Semgrep and gitleaks at zero; Trivy down to the accepted `HEALTHCHECK` Low; analyzers down to
the accepted false positive; 74 of 74 tests passing, the same four projects and the same counts
as the start. Then I asked for the closure document with the before-and-after table and the
status of every finding, checked the numbers against the baseline, and approved the push.

Two differences are visible outside the test suite and both are configuration: the apps refuse
to start without `Jwt:*` settings, and the demo accounts are created only when their passwords
are configured. The README says how to set both.

Output: `04-closure.md`, `evidence/03-final-*`.

## Reusing the method

On this run only step 4 went through a skill. Steps 1, 2, 3 and 5 were done in conversation.
Once the run was finished I had the agent capture each of those four as a skill from what had
worked: the commands, the scripts it had written along the way (the dependency-chain walker, the
advisory lookup, the scanner runner, the evidence capture), the document templates and the stop
points. The result is `.claude/TOOLKIT.md`, one page with the five steps, the rules and the
conventions, and five skills under `.claude/skills/`, one per step. Installing it on another
.NET repository is copying the `.claude/` folder; `/security-overview` asks for the four project
facts it needs and writes them to that repository's `CLAUDE.md`. The remediation patterns cover
shipped design-time packages, framework patch bumps, barely-used dependencies, hardcoded
secrets, seeded credentials, committed key material, token validation, debug surfaces, error
disclosure, root containers, compose secrets and mutable CI actions.

So by the end the process had stopped being a conversation and become a folder. `.claude/` is
what gets copied to the next repository. This folder, `docs/security-review/`, stays as it is:
the record of the first time the process ran, from the starting numbers to the closing ones,
with the evidence files and the per-commit log. The toolkit is the method; these documents are
the proof it was followed.
