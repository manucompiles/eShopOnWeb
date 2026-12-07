# <Project> - Codebase Overview

Step 1 of the security re-engineering pass. Written by the agent at commit `<sha>` and reviewed
by <name>. Nothing in the codebase was changed to produce it. Baseline evidence: `evidence/01-baseline-*`.

## 1. What the application is
<two paragraphs: purpose, why this codebase, repository facts table: framework, language, package management, history, licence, size, CI>

## 2. Architecture
<diagram or layered description; projects table: project, kind, lines, role; which project owns auth, token issue and validation, seeding, configuration>

## 3. Design
<domain; persistence; authentication (cookie, bearer, roles); configuration sources per environment; startup behaviour (migrations, seeding); cross-cutting (exceptions, health, CORS, Swagger)>

## 4. Functional features
<storefront / UI features with auth requirement; API routes table: method, route, auth>

## 5. Dependency map
<direct references per project; notes from the package file (dead entries, ancient pins, design-time packages shipped at runtime); table: flagged package, severity, chain to root reference; the fix surface in one paragraph; framework-upgrade scope statement>

## 6. Observations carried into step 2
<bullet list of things noticed while reading: constants that look like secrets, validation switched off, environment gating, credentials in config files, exposure in all environments. No classification here.>
