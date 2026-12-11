using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace FgaDashboard.App.Services;

public static class FlutterPreparationCache
{
    private static readonly HashSet<string> Excluded = new(StringComparer.OrdinalIgnoreCase)
    {
        "lib", "assets", "build", ".dart_tool", ".gradle", ".git", "node_modules", ".vercel", ".asset_filter_stash"
    };

    public static string SourceFingerprint(string directory)
    {
        var entries = SourceFiles(directory).OrderBy(path => path, StringComparer.OrdinalIgnoreCase)
            .Select(path => $"{Path.GetRelativePath(directory, path)}|{new FileInfo(path).Length}|{File.GetLastWriteTimeUtc(path).Ticks}");
        return Hash(string.Join('\n', entries));
    }

    private static IEnumerable<string> SourceFiles(string directory)
    {
        foreach (var file in Directory.EnumerateFiles(directory))
            if (!Path.GetFileName(file).StartsWith(".flutter-plugins", StringComparison.Ordinal)) yield return file;
        foreach (var child in Directory.EnumerateDirectories(directory))
        {
            if (Excluded.Contains(Path.GetFileName(child)) || (File.GetAttributes(child) & FileAttributes.ReparsePoint) != 0) continue;
            foreach (var file in SourceFiles(child)) yield return file;
        }
    }

    public static string DependencyFingerprint(string directory)
    {
        var inputs = new[] { "pubspec.yaml", "pubspec.lock", "pubspec_overrides.yaml" };
        var contents = inputs.Select(name => File.Exists(Path.Combine(directory, name))
            ? File.ReadAllText(Path.Combine(directory, name)) : $"missing:{name}");
        var properties = Path.Combine(directory, "android", "local.properties");
        var sdkProperties = File.Exists(properties) ? File.ReadLines(properties)
            .Where(line => line.StartsWith("flutter.sdk=") || line.StartsWith("sdk.dir="))
            .OrderBy(line => line, StringComparer.Ordinal) : Enumerable.Empty<string>();
        var sdk = File.Exists(properties) ? File.ReadLines(properties)
            .FirstOrDefault(line => line.StartsWith("flutter.sdk="))?[12..].Replace("\\\\", "\\").Replace("\\:", ":") : null;
        var version = sdk is null ? "" : Path.Combine(sdk, "bin", "cache", "flutter.version.json");
        return Hash(string.Join('\n', contents) + string.Join('\n', sdkProperties) + Environment.GetEnvironmentVariable("PUB_CACHE") +
            (File.Exists(version) ? File.ReadAllText(version) : ""));
    }

    public static bool Matches(string stamp, string fingerprint) => File.Exists(stamp) && File.ReadAllText(stamp) == fingerprint;

    public static bool DependenciesAvailable(string directory)
    {
        var config = Path.Combine(directory, ".dart_tool", "package_config.json");
        if (!File.Exists(config) || !File.Exists(Path.Combine(directory, ".flutter-plugins-dependencies"))) return false;
        try
        {
            using var document = JsonDocument.Parse(File.ReadAllText(config));
            return document.RootElement.GetProperty("packages").EnumerateArray().All(package =>
            {
                var root = new Uri(new Uri(config), package.GetProperty("rootUri").GetString()!);
                return root.IsFile && Directory.Exists(root.LocalPath);
            });
        }
        catch (Exception ex) when (ex is JsonException or KeyNotFoundException or UriFormatException or InvalidOperationException)
        {
            return false;
        }
    }

    private static string Hash(string value) => Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(value)));
}
