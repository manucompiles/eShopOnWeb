using System.Collections.Generic;

namespace Microsoft.eShopWeb.FunctionalTests;

/// <summary>
/// Seed account passwords used only by the tests, injected into configuration by the test fixtures.
/// The Web functional tests post these same values to the login form.
/// </summary>
public static class TestSeed
{
    public const string AdminPassword = "Pass@word1";
    public const string DemoUserPassword = "Pass@word1";

    public static Dictionary<string, string?> AsConfiguration() => new()
    {
        ["Seed:AdminPassword"] = AdminPassword,
        ["Seed:DemoUserPassword"] = DemoUserPassword
    };
}
