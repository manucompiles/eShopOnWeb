# eShopOnWeb - Codebase Overview

Step 1 of the security re-engineering exercise. I had the agent (Claude Code) read the
repository at commit `4da8212` (upstream `main`, 13 Jan 2025) and write this up; I reviewed it
before it was committed as the first change on the branch. It covers architecture, design,
functional features and the dependency map. Nothing in the codebase was changed to produce it.
How the exercise was run is in `00-working-notes.md`.

Baseline evidence captured at the same commit lives in [evidence/](evidence/):

- `01-baseline-tests.txt` - full `dotnet test` run: 74 tests, 0 failures
- `01-baseline-vulnerable-packages.txt` - `dotnet list package --vulnerable --include-transitive`
- `01-baseline-outdated-packages.txt` - `dotnet list package --outdated`

## 1. What the application is

eShopOnWeb is Microsoft's reference ASP.NET Core application for the free ebook *Architecting
Modern Web Applications with ASP.NET Core and Azure*. It is a small monolithic e-commerce
storefront: browse a catalogue, add items to a basket, check out, view orders. An admin can
manage the catalogue. Microsoft archived it in January 2025 in favour of `dotnet/eShop`.

It was chosen for this exercise because it is a real, working, tested application rather than a
deliberately vulnerable training app, and because it has sat untouched long enough to carry
genuine stale dependencies.

Repository facts at the baseline commit:

| | |
|---|---|
| Framework | .NET 8 (`net8.0`), ASP.NET Core 8.0.2, EF Core 8.0.2 |
| Language | C# 12, nullable enabled, implicit usings |
| Package management | Central (`Directory.Packages.props`) |
| History | 825 commits, March 2017 to January 2025 |
| Licence | MIT |
| Size | ~9,400 lines of C# across 6 source and 4 test projects |
| CI | GitHub Actions: build + test on push and PR |

## 2. Architecture

Clean Architecture in a single deployable. Dependencies point inward: UI and API depend on
Infrastructure and ApplicationCore, Infrastructure depends on ApplicationCore, ApplicationCore
depends on nothing application-specific.

```
                 +-----------------+      +------------------+
   browser --->  |  Web (MVC +     |      |  PublicApi       |  <--- BlazorAdmin (WASM)
                 |  Razor Pages)   |      |  (REST + JWT)    |       and any API client
                 +--------+--------+      +---------+--------+
                          |                         |
                          +-----------+-------------+
                                      v
                          +-----------------------+
                          |    Infrastructure     |   EF Core, Identity, JWT issue,
                          |                       |   seeding, migrations
                          +-----------+-----------+
                                      v
                          +-----------------------+
                          |    ApplicationCore    |   entities, aggregates, specs,
                          |                       |   services, interfaces
                          +-----------------------+
                                      ^
                          +-----------+-----------+
                          |     BlazorShared      |   DTOs, auth constants, validators
                          +-----------------------+   shared with BlazorAdmin

   Data: two SQL Server databases (Catalog, Identity). LocalDB in dev,
         Azure SQL Edge container under docker-compose, in-memory for tests.
```

### Projects

| Project | Kind | Lines | Role |
|---|---|---|---|
| `src/Web` | ASP.NET Core MVC + Razor Pages | 2,658 | Public storefront, cookie auth, hosts BlazorAdmin |
| `src/PublicApi` | ASP.NET Core minimal API | 1,070 | Catalogue REST API, JWT bearer auth, Swagger |
| `src/BlazorAdmin` | Blazor WebAssembly | 917 | Admin UI for catalogue CRUD, calls PublicApi |
| `src/BlazorShared` | class library | 290 | DTOs, role constants, FluentValidation rules |
| `src/Infrastructure` | class library | 2,923 | EF Core contexts, migrations, Identity, repositories, token service, seed data |
| `src/ApplicationCore` | class library | 792 | Domain model and business services |
| `tests/UnitTests` | xUnit | 933 | 44 tests, domain and web helpers |
| `tests/IntegrationTests` | xUnit | 147 | 3 tests, EF repository against in-memory DB |
| `tests/FunctionalTests` | xUnit + `WebApplicationFactory` | 633 | 12 tests, end-to-end HTTP against Web and PublicApi |
| `tests/PublicApiIntegrationTests` | MSTest + `WebApplicationFactory` | 318 | 15 tests, PublicApi endpoints incl. JWT auth |

Two solution files exist. `eShopOnWeb.sln` is the one CI builds. `Everything.sln` adds the
docker-compose project. All commands in this exercise use `eShopOnWeb.sln`.

## 3. Design

**Domain (ApplicationCore).** Three aggregates plus catalogue reference data:

- `Basket` / `BasketItem` - a buyer's current selection
- `Order` / `OrderItem` / `Address` / `CatalogItemOrdered` - a placed order with a snapshot of each item
- `Buyer` / `PaymentMethod` - minimal buyer record
- `CatalogItem`, `CatalogBrand`, `CatalogType` - the product catalogue

Data access goes through `IRepository<T>` / `IReadRepository<T>` with the Specification pattern
(Ardalis.Specification). Business rules live in `BasketService` and `OrderService`. Guard
clauses enforce invariants in entity constructors. Entities inherit `BaseEntity` with an `int Id`.

**Persistence (Infrastructure).** Two `DbContext`s: `CatalogContext` for shop data and
`AppIdentityDbContext` for ASP.NET Core Identity. Fluent configuration per entity. Migrations
are checked in. `Dependencies.ConfigureServices` chooses SQL Server or in-memory based on the
`UseOnlyInMemoryDatabase` setting; tests use in-memory.

**Authentication.**
- `Web` uses cookie authentication via ASP.NET Core Identity with the default UI. Cookies are
  `HttpOnly`, `Secure`, `SameSite=Lax`.
- `PublicApi` issues and validates HS256 JWTs. `IdentityTokenClaimService.GetTokenAsync` builds a
  7-day token with name and role claims. `POST /api/authenticate` returns it after a password
  sign-in with lockout enabled.
- Both share one `Administrators` role. Admin pages in `Web` and the create/update/delete
  catalogue endpoints in `PublicApi` require it.

**Configuration.** Standard `appsettings.json` with `Development` and `Docker` overlays.
Production (`else` branch in `Web/Program.cs`) reads connection strings from Azure Key Vault via
`DefaultAzureCredential`. Dev and Docker read them from the JSON files.

**Startup behaviour.** Both `Web` and `PublicApi` run EF migrations and seed data on every start,
including creating two users (`demouser@microsoft.com`, `admin@microsoft.com`).

**Cross-cutting.** `PublicApi` has a global `ExceptionMiddleware` that returns JSON. `Web` uses
the developer exception page in dev and `/Error` plus HSTS otherwise. Health checks are exposed
at `/health`. CORS on the API allows the configured `webBase` origin only.

## 4. Functional features

Storefront (`Web`, anonymous unless noted):

- Home page: paged catalogue with brand and type filters
- Basket: add, update quantities, remove, empty-item cleanup
- Checkout (authenticated): converts basket to order
- Order history and order detail (authenticated)
- Account management via Identity default UI: register, login, 2FA, password reset
- Admin catalogue page (Administrators) hosting the Blazor admin app
- `/health`, `/allservices` (dev only)

Admin (`BlazorAdmin`, Administrators via JWT):

- List, create, edit, delete catalogue items, including image upload

API (`PublicApi`):

| Method | Route | Auth |
|---|---|---|
| POST | `/api/authenticate` | none |
| GET | `/api/catalog-items` (paged, filterable) | none |
| GET | `/api/catalog-items/{id}` | none |
| POST | `/api/catalog-items` | Administrators |
| PUT | `/api/catalog-items` | Administrators |
| DELETE | `/api/catalog-items/{id}` | Administrators |
| GET | `/api/catalog-brands` | none |
| GET | `/api/catalog-types` | none |
| GET | `/swagger` | none |

## 5. Dependency map

All versions are pinned centrally in `Directory.Packages.props`. The per-project direct
references are below, followed by the chains that bring in the packages flagged by
`dotnet list package --vulnerable`.

### Direct references by project

| Project | Direct packages |
|---|---|
| ApplicationCore | Ardalis.GuardClauses, Ardalis.Result, Ardalis.Specification, System.Security.Claims 4.3.0, System.Text.Json 8.0.3 |
| Infrastructure | Ardalis.Specification.EntityFrameworkCore, Microsoft.AspNetCore.Identity.EntityFrameworkCore, Microsoft.EntityFrameworkCore.InMemory, Microsoft.EntityFrameworkCore.SqlServer, System.IdentityModel.Tokens.Jwt |
| Web | Ardalis.ListStartupServices, Ardalis.Specification, AutoMapper.Extensions.Microsoft.DependencyInjection, Azure.Extensions.AspNetCore.Configuration.Secrets, Azure.Identity, MediatR, BuildBundlerMinifier (Release), Microsoft.AspNetCore.Components.WebAssembly.Server, Microsoft.EntityFrameworkCore.InMemory, **Microsoft.VisualStudio.Web.CodeGeneration.Design**, Microsoft.Web.LibraryManager.Build, Microsoft.AspNetCore.Diagnostics.EntityFrameworkCore, Microsoft.AspNetCore.Identity.EntityFrameworkCore, Microsoft.AspNetCore.Identity.UI, Microsoft.EntityFrameworkCore.SqlServer, Microsoft.AspNetCore.Authentication.JwtBearer, Microsoft.EntityFrameworkCore.Tools (private), System.IdentityModel.Tokens.Jwt |
| PublicApi | Ardalis.ApiEndpoints, AutoMapper.Extensions.Microsoft.DependencyInjection, MinimalApi.Endpoint, Swashbuckle.AspNetCore (+SwaggerUI, Annotations), Microsoft.AspNetCore.Authentication.JwtBearer, Microsoft.AspNetCore.Diagnostics.EntityFrameworkCore, Microsoft.AspNetCore.Identity.EntityFrameworkCore, Microsoft.AspNetCore.Identity.UI, Microsoft.EntityFrameworkCore.InMemory, Microsoft.EntityFrameworkCore.SqlServer, Microsoft.EntityFrameworkCore.Tools, Microsoft.VisualStudio.Azure.Containers.Tools.Targets, **Microsoft.VisualStudio.Web.CodeGeneration.Design**, System.IdentityModel.Tokens.Jwt |
| BlazorAdmin | Blazored.LocalStorage, BlazorInputFile, Microsoft.AspNetCore.Components.Authorization, Microsoft.AspNetCore.Components.WebAssembly (+Authentication, DevServer), Microsoft.Extensions.Identity.Core, Microsoft.Extensions.Logging.Configuration, System.Net.Http.Json |
| BlazorShared | BlazorInputFile, FluentValidation |
| Tests | Microsoft.NET.Test.Sdk 17.9.0, xunit 2.7.0, MSTest, NSubstitute 5.1.0, Microsoft.AspNetCore.Mvc.Testing 8.0.2, coverlet |

Notes from reading the props file:

- `Microsoft.AspNetCore.Mvc 2.2.0` is declared in `Directory.Packages.props` but referenced by no project. Dead entry.
- `System.Security.Claims 4.3.0` dates from 2016. It is a no-op on .NET 8 (the type ships in the framework) and should not be referenced.
- `Microsoft.VisualStudio.Web.CodeGeneration.Design` is a Visual Studio scaffolding tool. It is referenced as a normal runtime dependency in both `Web` and `PublicApi` without `PrivateAssets`, so its entire dependency tree ships with the app.

### Vulnerable packages and how they arrive

Resolved from `obj/project.assets.json`. Each chain is read right to left: the rightmost
package is the one declared in the project file.

| Flagged package | Severity | Enters `Web` / `PublicApi` through |
|---|---|---|
| NuGet.Packaging 6.3.1 | **Critical** | NuGet.Protocol <- NuGet.DependencyResolver.Core <- NuGet.ProjectModel <- Microsoft.DotNet.Scaffolding.Shared <- **Microsoft.VisualStudio.Web.CodeGeneration.Design** |
| NuGet.Common 6.3.1, NuGet.Protocol 6.3.1 | High | same chain as above |
| System.Formats.Asn1 5.0.0 | High | (a) System.Security.Cryptography.Cng <- Microsoft.Data.SqlClient <- **Microsoft.EntityFrameworkCore.SqlServer 8.0.2**; (b) System.Security.Cryptography.Pkcs <- NuGet.Packaging <- (scaffolding chain) |
| System.Text.Json 8.0.3 | High | direct in **ApplicationCore**; also via Azure.Identity, Azure.Core, Microsoft.Extensions.DependencyModel (EF Tools and scaffolding) |
| Microsoft.Extensions.Caching.Memory 8.0.0 | High | Microsoft.EntityFrameworkCore <- **every EF Core 8.0.2 package** |
| Microsoft.AspNetCore.Components.WebAssembly.Server 8.0.2 | High | direct in **Web** |
| AutoMapper 12.0.1 | High (3 advisories) | **AutoMapper.Extensions.Microsoft.DependencyInjection 12.0.1** in Web and PublicApi |
| Azure.Identity 1.10.4 | Moderate | direct in **Web**; 1.10.3 also via Microsoft.Data.SqlClient everywhere |
| Microsoft.Identity.Client 4.56.0 | Low + Moderate | Azure.Identity; Microsoft.Data.SqlClient |

Reading this table, the fix surface is smaller than the 70 warning lines in the raw scan suggest.
The Critical and three Highs disappear if the scaffolding package stops shipping at runtime.
The remaining Highs are patch-level bumps within .NET 8 (EF Core 8.0.2 to the latest 8.0.x,
System.Text.Json 8.0.3 to 8.0.5, WebAssembly.Server 8.0.2 to the latest 8.0.x) plus an AutoMapper
upgrade. The Moderates follow from bumping Azure.Identity.

Upgrading the framework itself (net8.0 to net9.0 or net10.0) is out of scope. .NET 8 is in
support until November 2026, and a major-version move would risk behaviour changes this exercise
is required to avoid.

## 6. Observations carried into step 2

Things noticed while reading that are not dependency issues. They are listed here only so the
step 2 scan has a starting point; classification and CWE mapping happen there.

- `ApplicationCore/Constants/AuthorizationConstants.cs` holds a hardcoded JWT signing key and a
  hardcoded default password, both marked with `TODO` comments. The key signs every API token.
  The password is assigned to the seeded `admin@microsoft.com` account on every startup.
- `PublicApi/Program.cs` validates JWTs with `ValidateIssuer = false`,
  `ValidateAudience = false` and `RequireHttpsMetadata = false`.
- `appsettings.Docker.json` (Web and PublicApi) and `docker-compose.yml` contain the SQL Server
  `sa` password in clear text.
- `PublicApi` serves Swagger UI in every environment, not only Development.
- `PublicApi/Middleware/ExceptionMiddleware.cs` returns `exception.Message` to the client for
  unhandled exceptions.
- `AllowedHosts: "*"` sits inside the `Logging` section of both `appsettings.json` files, so it
  is never read. The effective value is the framework default, which is also `*`.
- `UseMigrationsEndPoint` and `UseShowAllServicesMiddleware` are correctly limited to
  Development and Docker environments.
