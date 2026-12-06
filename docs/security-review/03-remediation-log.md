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

### D-07 - Remove AutoMapper, map the three catalog DTOs explicitly
Pattern: P3
Changed: `src/PublicApi/CatalogDtoMappings.cs` (new), `src/PublicApi/MappingProfile.cs` (deleted), the three list endpoints under `src/PublicApi/*Endpoints/`, `src/PublicApi/Program.cs`, `src/PublicApi/PublicApi.csproj`, `src/Web/Web.csproj`, `Directory.Packages.props`
Why this shape: the only patched AutoMapper versions are 15.1.4 and 16.3.0. Reaching them from 12.0.1 means the v13 package consolidation (API change) and the v15 licence change. The code had three `CreateMap` lines doing flat property copies, two of them with a single rename. Three extension methods replace them exactly. Web referenced the package and never used it; that reference is gone too. The endpoints lose a constructor dependency and nothing else.
Verified: `dotnet list eShopOnWeb.sln package --vulnerable --include-transitive` -> AutoMapper absent (was High x3 in 4 projects). `dotnet build` -> 0 errors.
Tests: PublicApiIntegrationTests 15/15, FunctionalTests 12/12
Behaviour: unchanged

