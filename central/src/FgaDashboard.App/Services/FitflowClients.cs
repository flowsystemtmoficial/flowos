using System.IO;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace FgaDashboard.App.Services;

public sealed record FitflowClient(string Slug, string Name, string? ConfigPath)
{
    public override string ToString() => $"{Name} ({Slug})";
}

public static class FitflowClients
{
    public static FitflowClient[] Load(AppPaths paths)
    {
        var clients = new List<FitflowClient>();
        var directory = Path.Combine(paths.Frontend, "clients");
        if (!Directory.Exists(directory)) return [];
        foreach (var folder in Directory.EnumerateDirectories(directory))
        {
            if (Path.GetFileName(folder).StartsWith('_')) continue;
            var file = Path.Combine(folder, "config.json");
            if (!File.Exists(file)) continue;
            try
            {
                using var doc = JsonDocument.Parse(File.ReadAllText(file));
                var root = doc.RootElement;
                var package = Read(root, "package_id");
                if (!package.Contains("fitflow", StringComparison.OrdinalIgnoreCase) &&
                    !package.Contains("fightflow", StringComparison.OrdinalIgnoreCase)) continue;
                var slug = Read(root, "org_slug");
                if (!IsValidSlug(slug)) continue;
                clients.Add(new(slug, Read(root, "app_name"), file));
            }
            catch (JsonException) { }
        }
        return clients.DistinctBy(c => c.Slug).OrderBy(c => c.Name).ToArray();
    }

    public static bool IsValidSlug(string slug) => Regex.IsMatch(slug, "^[a-z0-9][a-z0-9_-]*$");

    private static string Read(JsonElement root, string key) =>
        root.TryGetProperty(key, out var value) && value.ValueKind == JsonValueKind.String
            ? value.GetString() ?? "" : "";

    public static async Task<string> WriteDefinesAsync(AppPaths paths, string workspace, string slug,
        IReadOnlyDictionary<string, string>? backendDefines = null)
    {
        if (!IsValidSlug(slug)) throw new ArgumentException("Slug de academia inválido.");
        var defines = new Dictionary<string, string> { ["ORG_SLUG"] = slug };
        var client = Load(paths).FirstOrDefault(c => c.Slug == slug);
        if (client?.ConfigPath is { } configPath)
        {
            using var doc = JsonDocument.Parse(await File.ReadAllTextAsync(configPath));
            foreach (var key in new[] { "app_name", "primary_color", "secondary_color", "logo_url", "server_url" })
            {
                var value = Read(doc.RootElement, key);
                if (value.Length > 0) defines[key.ToUpperInvariant()] = value;
            }
        }
        if (backendDefines is not null)
            foreach (var (key, value) in backendDefines) defines[key] = value;
        var file = Path.Combine(workspace, "dashboard-client-defines.json");
        await File.WriteAllTextAsync(file, JsonSerializer.Serialize(defines));
        return file;
    }
}
