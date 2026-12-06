using System.Collections.Generic;

namespace Microsoft.eShopWeb.FunctionalTests;

/// <summary>
/// JWT values used only by the tests, injected into configuration by the test fixtures.
/// </summary>
public static class TestJwt
{
    public const string SigningKey = "eShopOnWeb-test-signing-key-do-not-use-outside-tests";
    public const string Issuer = "eShopOnWeb.Tests";
    public const string Audience = "eShopOnWeb.Tests";

    public static Dictionary<string, string?> AsConfiguration() => new()
    {
        ["Jwt:SigningKey"] = SigningKey,
        ["Jwt:Issuer"] = Issuer,
        ["Jwt:Audience"] = Audience
    };
}
