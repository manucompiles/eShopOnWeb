using System.Threading.Tasks;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;

namespace Microsoft.eShopWeb.Infrastructure.Identity;

public class AppIdentityDbContextSeed
{
    public const string DemoUserName = "demouser@microsoft.com";
    public const string AdminUserName = "admin@microsoft.com";

    public static async Task SeedAsync(AppIdentityDbContext identityDbContext, UserManager<ApplicationUser> userManager, RoleManager<IdentityRole> roleManager, SeedSettings seedSettings, ILogger logger)
    {
        if (identityDbContext.Database.IsSqlServer())
        {
            identityDbContext.Database.Migrate();
        }

        await roleManager.CreateAsync(new IdentityRole(BlazorShared.Authorization.Constants.Roles.ADMINISTRATORS));

        if (seedSettings.DemoUserPassword is null)
        {
            logger.LogInformation("Seed:DemoUserPassword is not configured; the demo user {UserName} is not created.", DemoUserName);
        }
        else
        {
            var defaultUser = new ApplicationUser { UserName = DemoUserName, Email = DemoUserName };
            await userManager.CreateAsync(defaultUser, seedSettings.DemoUserPassword);
        }

        if (seedSettings.AdminPassword is null)
        {
            logger.LogInformation("Seed:AdminPassword is not configured; the administrator {UserName} is not created.", AdminUserName);
            return;
        }

        var adminUser = new ApplicationUser { UserName = AdminUserName, Email = AdminUserName };
        await userManager.CreateAsync(adminUser, seedSettings.AdminPassword);
        adminUser = await userManager.FindByNameAsync(AdminUserName);
        if (adminUser != null)
        {
            await userManager.AddToRoleAsync(adminUser, BlazorShared.Authorization.Constants.Roles.ADMINISTRATORS);
        }
    }
}
