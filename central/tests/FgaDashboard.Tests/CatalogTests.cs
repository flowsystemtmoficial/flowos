using FgaDashboard.App.Services;
using Xunit;

namespace FgaDashboard.Tests;

public class CatalogTests
{
    [Fact]
    public void ModuleKeys_AreUniqueAndHaveCardText()
    {
        var keys = CatalogService.Modules.Select(m => m.Key).ToList();
        Assert.Equal(keys.Count, keys.Distinct().Count());
        foreach (var module in CatalogService.Modules)
        {
            Assert.False(string.IsNullOrWhiteSpace(module.Description), $"{module.Key}: descrição vazia");
            Assert.Matches("^#[0-9A-Fa-f]{6}$", module.Accent);
            Assert.NotEmpty(module.Resources);
            Assert.NotEmpty(module.Actions);
        }
    }

    [Fact]
    public void ActionKeys_AreUniquePerModule()
    {
        foreach (var module in CatalogService.Modules)
        {
            var keys = module.Actions.Select(a => a.Key).ToList();
            Assert.True(keys.Count == keys.Distinct().Count(), $"{module.Key}: ação duplicada");
        }
    }

    [Fact]
    public void FlutterModules_HaveBuildConfig()
    {
        // Só o `run` de Flutter declara dispositivos (o PDV desktop .NET também tem `run`).
        foreach (var module in CatalogService.Modules.Where(m => m.Actions.Any(a => a.Key == "apk" || (a.Key == "run" && a.DeviceOptions is not null))))
            Assert.True(ModuleConfig.All.ContainsKey(module.Key), $"{module.Key}: sem ModuleConfig");
    }

    [Fact]
    public void ProductionActions_AreMarkedDanger()
    {
        Assert.True(CatalogService.FindAction("servidor", "git-push-ci")!.Danger);
        Assert.True(CatalogService.FindAction("all", "deploy")!.Danger);
    }
}
