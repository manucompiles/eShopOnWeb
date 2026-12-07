using System.Collections.Generic;

namespace PublicApiIntegrationTests;

/// <summary>
/// JWT values used only by the tests. They must match appsettings.test.json in this project.
/// </summary>
public static class TestJwt
{
    public const string SigningKey = "eShopOnWeb-test-signing-key-do-not-use-outside-tests";
    public const string Issuer = "eShopOnWeb.Tests";
    public const string Audience = "eShopOnWeb.Tests";
}
