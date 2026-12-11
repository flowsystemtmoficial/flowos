using FgaDashboard.App.Services;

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
    Check(source == FlutterPreparationCache.SourceFingerprint(directory), "Dart and build outputs must not trigger synchronization");
    File.WriteAllText(Path.Combine(directory, "pubspec.yaml"), "name: changed");
    Check(source != FlutterPreparationCache.SourceFingerprint(directory), "Changed configuration must trigger synchronization");
    Check(dependencies != FlutterPreparationCache.DependencyFingerprint(directory), "Changed pubspec must invalidate dependency cache");
    dependencies = FlutterPreparationCache.DependencyFingerprint(directory);
    File.WriteAllText(Path.Combine(directory, "pubspec_overrides.yaml"), "dependency_overrides: {}");
    Check(dependencies != FlutterPreparationCache.DependencyFingerprint(directory), "Overrides must invalidate dependency cache");
    File.Delete(Path.Combine(directory, "pubspec_overrides.yaml"));
    Check(dependencies == FlutterPreparationCache.DependencyFingerprint(directory), "Deleted overrides must invalidate dependency cache");
    Directory.CreateDirectory(Path.Combine(directory, "android"));
    var sdk = Path.Combine(directory, "sdk");
    Directory.CreateDirectory(Path.Combine(sdk, "bin", "cache"));
    File.WriteAllText(Path.Combine(directory, "android", "local.properties"), "flutter.sdk=" + sdk.Replace("\\", "/"));
    var version = Path.Combine(sdk, "bin", "cache", "flutter.version.json");
    File.WriteAllText(version, "version-one");
    dependencies = FlutterPreparationCache.DependencyFingerprint(directory);
    File.WriteAllText(version, "version-two");
    Check(dependencies != FlutterPreparationCache.DependencyFingerprint(directory), "SDK upgrades must invalidate dependency cache");
    dependencies = FlutterPreparationCache.DependencyFingerprint(directory);
    File.AppendAllText(Path.Combine(directory, "android", "local.properties"), "\nflutter.buildMode=release\nflutter.versionCode=42\n");
    Check(dependencies == FlutterPreparationCache.DependencyFingerprint(directory), "Generated Android build settings must not invalidate dependencies");
    var triforce = ModuleConfig.All["alinhamento"];
    foreach (var device in new[] { "web", "webserver", "wifi" })
        Check(triforce.RunFlavorArgument(device) == "", "Web runs must not receive native flavor arguments");
    foreach (var device in new[] { "mobile", "windows" })
        Check(triforce.RunFlavorArgument(device) == "--flavor alinhamento", "Native runs must retain their flavor");
    Check(!FlutterPreparationCache.DependenciesAvailable(directory), "Missing package configuration must require pub get");
    Directory.CreateDirectory(Path.Combine(directory, ".dart_tool"));
    File.WriteAllText(Path.Combine(directory, ".flutter-plugins-dependencies"), "{}");
    var config = Path.Combine(directory, ".dart_tool", "package_config.json");
    File.WriteAllText(config, """{"packages":[{"rootUri":"../lib/"}]}""");
    Check(FlutterPreparationCache.DependenciesAvailable(directory), "Existing package roots should be reusable");
    File.WriteAllText(config, """{"packages":[{"rootUri":"../removed-package/"}]}""");
    Check(!FlutterPreparationCache.DependenciesAvailable(directory), "Deleted pub cache packages must force pub get");
    File.WriteAllText(config, "invalid json");
    Check(!FlutterPreparationCache.DependenciesAvailable(directory), "Corrupt package configuration must force pub get");
    foreach (var module in CatalogService.Modules.Where(module => module.Actions.Any(action => action.Key == "run")))
    {
        Check(module.Actions.Any(action => action.Key == "apk"), $"{module.Key}: local APK action missing");
        Check(module.Actions.Any(action => action.Key == "apk-fast"), $"{module.Key}: fast APK action missing");
    }
    Console.WriteLine("PASS: preparation invalidation, package recovery and APK catalog.");
}
finally
{
    Directory.Delete(directory, recursive: true);
}

static void Check(bool condition, string message)
{
    if (!condition) throw new InvalidOperationException(message);
}
