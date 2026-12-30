using FgaDashboard.App.Services;
using Xunit;

namespace FgaDashboard.Tests;

public class BuildPerformanceTests
{
    [Fact]
    public void PreparationCache_InvalidatesOnlyWhenNeeded()
    {
        var directory = Path.Combine(Path.GetTempPath(), "flowos-build-cache-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(directory);
        try
        {
                File.WriteAllText(Path.Combine(directory, "pubspec.yaml"), "name: test");
                var source = FlutterPreparationCache.SourceFingerprint(directory);
                var dependencies = FlutterPreparationCache.DependencyFingerprint(directory);
                Directory.CreateDirectory(Path.Combine(directory, "lib"));
                File.WriteAllText(Path.Combine(directory, "lib", "main.dart"), "void main() {}");
                Directory.CreateDirectory(Path.Combine(directory, "build"));
                File.WriteAllText(Path.Combine(directory, "build", "output"), "generated");
                Assert.True(source == FlutterPreparationCache.SourceFingerprint(directory), "Dart and build outputs must not trigger synchronization");
                File.WriteAllText(Path.Combine(directory, "pubspec.yaml"), "name: changed");
                Assert.True(source != FlutterPreparationCache.SourceFingerprint(directory), "Changed configuration must trigger synchronization");
                Assert.True(dependencies != FlutterPreparationCache.DependencyFingerprint(directory), "Changed pubspec must invalidate dependency cache");
                dependencies = FlutterPreparationCache.DependencyFingerprint(directory);
                File.WriteAllText(Path.Combine(directory, "pubspec_overrides.yaml"), "dependency_overrides: {}");
                Assert.True(dependencies != FlutterPreparationCache.DependencyFingerprint(directory), "Overrides must invalidate dependency cache");
                File.Delete(Path.Combine(directory, "pubspec_overrides.yaml"));
                Assert.True(dependencies == FlutterPreparationCache.DependencyFingerprint(directory), "Deleted overrides must invalidate dependency cache");
                Directory.CreateDirectory(Path.Combine(directory, "android"));
                var sdk = Path.Combine(directory, "sdk");
                Directory.CreateDirectory(Path.Combine(sdk, "bin", "cache"));
                File.WriteAllText(Path.Combine(directory, "android", "local.properties"), "flutter.sdk=" + sdk.Replace("\\", "/"));
                var version = Path.Combine(sdk, "bin", "cache", "flutter.version.json");
                File.WriteAllText(version, "version-one");
                dependencies = FlutterPreparationCache.DependencyFingerprint(directory);
                File.WriteAllText(version, "version-two");
                Assert.True(dependencies != FlutterPreparationCache.DependencyFingerprint(directory), "SDK upgrades must invalidate dependency cache");
                dependencies = FlutterPreparationCache.DependencyFingerprint(directory);
                File.AppendAllText(Path.Combine(directory, "android", "local.properties"), "\nflutter.buildMode=release\nflutter.versionCode=42\n");
                Assert.True(dependencies == FlutterPreparationCache.DependencyFingerprint(directory), "Generated Android build settings must not invalidate dependencies");
                var triforce = ModuleConfig.All["alinhamento"];
                foreach (var device in new[] { "web", "webserver", "wifi" })
                    Assert.True(triforce.RunFlavorArgument(device) == "", "Web runs must not receive native flavor arguments");
                foreach (var device in new[] { "mobile", "windows" })
                    Assert.True(triforce.RunFlavorArgument(device) == "--flavor alinhamento", "Native runs must retain their flavor");
                Assert.True(!FlutterPreparationCache.DependenciesAvailable(directory), "Missing package configuration must require pub get");
                Directory.CreateDirectory(Path.Combine(directory, ".dart_tool"));
                File.WriteAllText(Path.Combine(directory, ".flutter-plugins-dependencies"), "{}");
                var config = Path.Combine(directory, ".dart_tool", "package_config.json");
                File.WriteAllText(config, """{"packages":[{"rootUri":"../lib/"}]}""");
                Assert.True(FlutterPreparationCache.DependenciesAvailable(directory), "Existing package roots should be reusable");
                File.WriteAllText(config, """{"packages":[{"rootUri":"../removed-package/"}]}""");
                Assert.True(!FlutterPreparationCache.DependenciesAvailable(directory), "Deleted pub cache packages must force pub get");
                File.WriteAllText(config, "invalid json");
                Assert.True(!FlutterPreparationCache.DependenciesAvailable(directory), "Corrupt package configuration must force pub get");
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    [Fact]
    public void Catalog_EveryFlutterAppHasLocalAndFastApk()
    {
            // Só o `run` de Flutter declara dispositivos (o PDV desktop .NET também tem `run`).
            foreach (var module in CatalogService.Modules.Where(module => module.Actions.Any(action => action.Key == "run" && action.DeviceOptions is not null)))
            {
                Assert.True(module.Actions.Any(action => action.Key == "apk"), $"{module.Key}: local APK action missing");
                Assert.True(module.Actions.Any(action => action.Key == "apk-fast"), $"{module.Key}: fast APK action missing");
            }
    }

    [Fact]
    public void DeployStamps_SkipUnchangedProducts()
    {
        var directory = Path.Combine(Path.GetTempPath(), "flowos-build-cache-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(directory);
        try
        {
                var app = Path.Combine(directory, "app");
                var stamps = Path.Combine(directory, "stamps");
                Directory.CreateDirectory(Path.Combine(app, "lib"));
                Directory.CreateDirectory(Path.Combine(app, "assets"));
                File.WriteAllText(Path.Combine(app, "lib", "main.dart"), "void main() {}");
                File.WriteAllText(Path.Combine(app, "assets", "a.png"), "x");
                File.WriteAllText(Path.Combine(app, "pubspec.yaml"), "name: app");
                var barber = ModuleConfig.All["barber"];
                var fp = DeployStamps.Fingerprint(app, barber);
                Assert.True(!DeployStamps.IsUpToDate("barber", fp, stamps), "No stamp means the product must deploy");
                DeployStamps.Save("barber", fp, stamps);
                Assert.True(DeployStamps.IsUpToDate("barber", DeployStamps.Fingerprint(app, barber), stamps), "Unchanged sources must be skipped");
                Directory.CreateDirectory(Path.Combine(app, "web"));
                File.WriteAllText(Path.Combine(app, "web", "index.html"), "patched by the build");
                Assert.True(DeployStamps.Fingerprint(app, barber) == fp, "web/ is rewritten by the build and must not change the fingerprint");
                File.WriteAllText(Path.Combine(app, "lib", "main.dart"), "void main() { print(1); }");
                Assert.True(!DeployStamps.IsUpToDate("barber", DeployStamps.Fingerprint(app, barber), stamps), "Changed lib must redeploy");
                Assert.True(DeployStamps.Fingerprint(app, barber) != DeployStamps.Fingerprint(app, ModuleConfig.All["tracker"]), "Fingerprint is per product");
                DeployStamps.Clear(stamps);
                Assert.True(!DeployStamps.IsUpToDate("barber", fp, stamps), "Clear must forget every deploy");
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    [Fact]
    public void AssetFilters_MatchCiFilterNames()
    {
            Assert.True(ModuleConfig.All["alinhamento"].AssetFilterName == "triforce", "Triforce maps to the triforce asset filter");
            Assert.True(ModuleConfig.All["imobgrowth"].AssetFilterName == "imobgrowth", "ImobGrowth must be filtered");
            Assert.True(ModuleConfig.All["autoflow"].AssetFilterName == "autoflow", "AutoFlow must be filtered");
            Assert.True(ModuleConfig.All["bioflow"].AssetFilterName == "bioflow", "BioFlow must be filtered");
            Assert.True(ModuleConfig.All["conectaplay"].AssetFilterName is null, "Products without a flavor stay unfiltered");
    }
}
