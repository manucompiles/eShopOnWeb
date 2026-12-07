# eShopOnWeb security re-engineering

Follow `.claude/TOOLKIT.md`. It holds the process, the rules and the conventions; the five
skills under `.claude/skills/` hold the how.

## Project facts

- Solution: `eShopOnWeb.sln`
- Build and test: `dotnet build eShopOnWeb.sln`, `dotnet test eShopOnWeb.sln` (74 tests at baseline)
- Docs folder: `docs/security-review/`
- Stack: .NET 8 (`net8.0`), ASP.NET Core, EF Core, Blazor WebAssembly, central package management
- Branches: `main` is upstream `4da8212`, untouched. Work is on `security-reengineering`, presented as pull request #1 in this fork.

## Writing

Short sentences. No em dashes. No hype. Documents are for a reviewer who has not seen this repo.
