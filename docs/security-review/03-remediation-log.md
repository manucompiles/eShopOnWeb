# eShopOnWeb - Remediation Log

Step 4 of the security re-engineering exercise. One entry per fix commit, in the order the
commits were made. Every change was made by the agent (Claude Code) through the
`security-remediation` skill, with the diff reviewed before commit. Pattern numbers refer to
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

