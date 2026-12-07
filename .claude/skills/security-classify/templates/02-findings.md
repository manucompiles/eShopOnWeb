# <Project> - Security Findings

Steps 2 and 3. Baseline commit `<sha>`. Nothing has been fixed yet; the remediation plan is at the end.

## How the scan was run
<table: source, covers, evidence file. One paragraph: containers, nothing installed, nothing changed. One paragraph: where severities come from.>

## Summary
<table: severity, count, IDs. One sentence on what will be fixed and what is accepted.>

## 1. Dependencies
<table: ID, Sev, package (resolved), advisory, CVSS, CWE, OWASP, reaches runtime via, fix. Notes on judgement calls (removal vs upgrade). Framework-upgrade scope statement.>

## 2. Secrets
<table: ID, Sev, finding, location, CWE, OWASP, fix. Justify any High-not-Critical.>

## 3. Code
<table: ID, Sev, finding, location, source (rule id), CWE, OWASP, fix. State what was looked for and not found (injection, raw SQL, deserialisation, path construction).>

## 4. Configuration and infrastructure
<table: ID, Sev, finding, location, source, CWE, OWASP, fix. Compose reviewed by hand.>

## 5. Remediation plan
<table: #, commit scope, closes, verified by. Order: removals, bumps, secrets, code, infra, CI. Expected end state and what stays open by choice.>

## Decisions needed before any fix
<numbered list: decision, options, recommendation>
