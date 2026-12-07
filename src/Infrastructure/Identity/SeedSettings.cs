using Microsoft.Extensions.Configuration;

namespace Microsoft.eShopWeb.Infrastructure.Identity;

/// <summary>
/// Passwords for the two demonstration accounts created at startup, read from the "Seed"
/// configuration section. Each account is created only when its password is configured. The
/// values are secrets: user secrets or environment variables (Seed__AdminPassword,
/// Seed__DemoUserPassword), never a committed appsettings file.
/// </summary>
public class SeedSettings
{
    public const string SectionName = "Seed";

    public string? AdminPassword { get; init; }
    public string? DemoUserPassword { get; init; }

    public static SeedSettings FromConfiguration(IConfiguration configuration)
    {
        var section = configuration.GetSection(SectionName);
        return new SeedSettings
        {
            AdminPassword = NullIfEmpty(section[nameof(AdminPassword)]),
            DemoUserPassword = NullIfEmpty(section[nameof(DemoUserPassword)])
        };
    }

    private static string? NullIfEmpty(string? value) => string.IsNullOrWhiteSpace(value) ? null : value;
}
