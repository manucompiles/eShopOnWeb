# Security re-engineering toolkit

A repeatable way to take an existing .NET codebase to a clean security scan without changing
what it does, run by an agent under a human's direction. Five skills, one per step, in this
folder. Copy `.claude/` into a repository to install it; nothing else is needed.

## The five steps

| Step | Skill | Produces | Stop before continuing |
|---|---|---|---|
| 1. Document | `security-overview` | `docs/security-review/01-codebase-overview.md`, baseline evidence (`01-baseline-*`) | Human reads the overview and confirms the baseline test count |
| 2. Scan | `security-scan` | raw scanner output (`02-*`) and the manual-read list | Human sees the raw counts per source and the list |
| 3. Classify | `security-classify` | `02-findings.md`: IDs, severity, CWE, OWASP, remediation plan | Human makes the recorded decisions (what to remove vs upgrade, what to accept) |
| 4. Fix | `security-remediation` | one commit per finding group, one log entry each in `03-remediation-log.md` | Human reads each diff and approves each commit |
| 5. Prove | `security-verify` | final evidence (`03-final-*`), `04-closure.md` | Human approves the push |

Run them in order. Each skill is also runnable by name (`/security-scan`). Each one stops at
the point in the last column and does not continue on its own.

## Rules that hold across all steps

- The agent makes every change to the tree. The human decides, reviews and approves.
- Behaviour is frozen. The test count at the end equals the test count at the start.
- Stay on the current framework major. Patch bumps only. A framework upgrade is a different job.
- Secrets move to configuration, never to a committed file. Startup fails if a required
  secret is missing. Tests carry their own test values.
- Prove with the tool that found it. Dependency: the vulnerability audit. Code: the analyzer or
  Semgrep rule. Secret: the secret scanner. Configuration: Trivy.
- Nothing is committed or pushed without the human saying so.
- Scanners run from their official containers. Nothing is installed on the host.

## Conventions

- All documents under `docs/security-review/`, numbered `00` to `04`. Raw output under
  `docs/security-review/evidence/`, prefixed `01-baseline-`, `02-`, `03-final-`.
- Finding IDs: `D-` dependencies, `S-` secrets, `C-` code, `I-` infrastructure and CI.
- Severity: Critical, High, Medium, Low, Info. Dependency severity comes from the advisory;
  everything else is a stated judgement with its reasoning next to it.
- Commit subject: `fix(security): <what> (<IDs>; <CWEs>)`. Conventional prefix, no trailers.
- `main` stays as inherited. Work goes on one branch and is presented as a pull request.

## On a new repository

```
cp -r <this>/.claude <repo>/.claude
```

Then run `/security-overview`. It looks for a "Project facts" section in the repository's
root `CLAUDE.md` (solution file, test command, docs folder, stack) and asks for those four
things if they are missing, then writes them. Every later step reads the same section.

## What is stack-specific

The scanner set, the build and test commands and the remediation patterns are written for
.NET 8 and later. Steps 1, 2, 3 and 5 are otherwise stack-neutral; adapting the toolkit to
another stack means replacing those three things, not the process.

## Where this came from

First run: Microsoft's eShopOnWeb (`docs/security-review/` in the eShopOnWeb repository has the
full trail). On that run step 4 went through `security-remediation`; steps 1, 2, 3 and 5
were done in conversation and captured as the other four skills afterwards from what worked.
