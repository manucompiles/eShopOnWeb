# eShopOnWeb security re-engineering

This is a fork of `dotnet-architecture/eShopOnWeb` used for a security re-engineering exercise.
`main` is upstream, untouched. All work is on `security-reengineering`.

## What we are doing

Five steps, in order, each leaving evidence in `docs/security-review/`:

1. Document the codebase (`01-codebase-overview.md`)
2. Find all vulnerabilities: code, dependencies, secrets, configuration (`02-findings.md`)
3. Classify them with severity, CWE and OWASP mapping (same file)
4. Fix every Critical and High through the agent, driven by `.claude/skills/security-remediation`
5. Rescan to prove closure; run the full test suite to prove behaviour is unchanged (`03-*`)

## Rules for the agent

- Every change to the tree is made by the agent. No hand edits.
- Use the `security-remediation` skill for every fix. One finding group per commit.
- Behaviour is frozen. 74 tests passed at baseline; 74 must pass at the end.
- Stay on .NET 8. Patch bumps only. No framework major upgrade.
- Secrets go to configuration, never to a committed file. Startup fails if a required secret is missing.
- Never commit or push unless asked. Stage, show the message, wait.
- Commit messages: conventional prefix, say what and why, no trailers, no tool attribution.

## Running things

```
dotnet test eShopOnWeb.sln
dotnet list eShopOnWeb.sln package --vulnerable --include-transitive
```

Scanners run from Docker images; see the skill for the exact commands. Nothing is installed on the host.

## Writing

Short sentences. No em dashes. No hype. Documents are for a reviewer who has not seen this repo.
