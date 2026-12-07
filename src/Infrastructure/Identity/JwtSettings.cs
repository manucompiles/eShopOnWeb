using System;
using System.Text;
using Microsoft.Extensions.Configuration;
using Microsoft.IdentityModel.Tokens;

namespace Microsoft.eShopWeb.Infrastructure.Identity;

/// <summary>
/// JWT signing settings, read from the "Jwt" configuration section. The signing key is a secret:
/// supply it through user secrets, an environment variable (Jwt__SigningKey) or a vault, never
/// through a committed appsettings file. Startup fails if it is missing or too short.
/// </summary>
public class JwtSettings
{
    public const string SectionName = "Jwt";
    public const int MinimumKeyLengthBytes = 32;

    public string SigningKey { get; init; } = string.Empty;
    public string Issuer { get; init; } = string.Empty;
    public string Audience { get; init; } = string.Empty;

    public SymmetricSecurityKey SecurityKey => new(Encoding.UTF8.GetBytes(SigningKey));

    public static JwtSettings FromConfiguration(IConfiguration configuration)
    {
        var section = configuration.GetSection(SectionName);
        var settings = new JwtSettings
        {
            SigningKey = section[nameof(SigningKey)] ?? string.Empty,
            Issuer = section[nameof(Issuer)] ?? string.Empty,
            Audience = section[nameof(Audience)] ?? string.Empty
        };
        settings.Validate();
        return settings;
    }

    public void Validate()
    {
        if (string.IsNullOrWhiteSpace(SigningKey) || Encoding.UTF8.GetByteCount(SigningKey) < MinimumKeyLengthBytes)
        {
            throw new InvalidOperationException(
                $"Configuration value '{SectionName}:{nameof(SigningKey)}' is missing or shorter than {MinimumKeyLengthBytes} bytes. " +
                $"For local development run: dotnet user-secrets set \"{SectionName}:{nameof(SigningKey)}\" \"<a long random value>\" " +
                $"in both src/Web and src/PublicApi. Otherwise set the environment variable {SectionName}__{nameof(SigningKey)}.");
        }
        if (string.IsNullOrWhiteSpace(Issuer))
        {
            throw new InvalidOperationException($"Configuration value '{SectionName}:{nameof(Issuer)}' is missing.");
        }
        if (string.IsNullOrWhiteSpace(Audience))
        {
            throw new InvalidOperationException($"Configuration value '{SectionName}:{nameof(Audience)}' is missing.");
        }
    }
}
