using System.IO;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Text.Json;
using System.Text.Json.Serialization;
using FgaDashboard.App.Services;
using Microsoft.Extensions.Configuration;

namespace FgaDashboard.App.Services.Actions;

public sealed class ApkManifestEntry
{
    [JsonPropertyName("id")] public required string Id { get; init; }
    [JsonPropertyName("slug")] public required string Slug { get; init; }
    [JsonPropertyName("name")] public required string Name { get; init; }
    [JsonPropertyName("file")] public required string File { get; init; }
    [JsonPropertyName("versionName")] public string? VersionName { get; init; }
    [JsonPropertyName("buildNumber")] public string? BuildNumber { get; init; }
    [JsonPropertyName("abi")] public string? Abi { get; init; }
    [JsonPropertyName("sizeBytes")] public long SizeBytes { get; init; }
    [JsonPropertyName("featured")] public bool Featured { get; init; }
    [JsonPropertyName("logo")] public string? Logo { get; set; }
    [JsonPropertyName("updatedAt")] public string UpdatedAt { get; init; } = DateTime.UtcNow.ToString("o");
}

/// <summary>
/// Publicação de APKs/OTA/manifest pra VPS — porta scripts/lib/apk_downloads.sh (curl multipart)
/// e scripts/update_apk_manifest.mjs, trocando curl por HttpClient e node por System.Text.Json.
/// </summary>
public sealed class PublishService
{
    private readonly HttpClient _http;
    private readonly AppPaths _paths;
    private readonly string _apkPublicBaseUrl;
    private readonly string _apkUploadApiUrl;

    private string ApkDownloadsDir => Path.Combine(_paths.Pagina, "public", "downloads", "apks");
    private string ApkIconsDir => Path.Combine(_paths.Pagina, "public", "downloads", "icons");
    private string ApkManifestPath => Path.Combine(_paths.Pagina, "public", "downloads", "manifest.json");

    public PublishService(HttpClient http, AppPaths paths, IConfiguration config)
    {
        _http = http;
        _paths = paths;
        _apkPublicBaseUrl = (config["Api:VpsApiUrl"] ?? "https://api.fgaos.com.br").TrimEnd('/');
        _apkUploadApiUrl = $"{_apkPublicBaseUrl}/admin/downloads";
    }

    private string? ResolveUploadToken()
    {
        var token = Environment.GetEnvironmentVariable("APK_UPLOAD_TOKEN");
        if (!string.IsNullOrWhiteSpace(token)) return token;
        token = Environment.GetEnvironmentVariable("MCP_SECRET_TOKEN");
        if (!string.IsNullOrWhiteSpace(token)) return token;

        var envFile = Path.Combine(_paths.Servidor, ".env");
        if (!File.Exists(envFile)) return null;
        foreach (var line in File.ReadLines(envFile).Reverse())
        {
            var trimmed = line.Trim();
            foreach (var prefix in new[] { "APK_UPLOAD_TOKEN=", "MCP_SECRET_TOKEN=" })
            {
                if (trimmed.StartsWith(prefix, StringComparison.Ordinal))
                {
                    var value = trimmed[prefix.Length..].Trim().Trim('"', '\'');
                    if (value.Length > 0) return value;
                }
            }
        }
        return null;
    }

    private static string Slugify(string value)
    {
        var lower = value.ToLowerInvariant();
        var slug = System.Text.RegularExpressions.Regex.Replace(lower, "[^a-z0-9]+", "-").Trim('-');
        return slug;
    }

    private async Task<bool> UploadMultipartAsync(JobContext ctx, string path, IEnumerable<(string Name, string Value)> fields, (string FieldName, string FilePath, string FileName, string ContentType)? file)
    {
        if (Environment.GetEnvironmentVariable("SKIP_APK_VPS_UPLOAD") == "1")
        {
            ctx.WriteLine("Upload VPS pulado (SKIP_APK_VPS_UPLOAD=1)");
            return true;
        }

        var token = ResolveUploadToken();
        if (token is null)
        {
            ctx.WriteLine("Sem APK_UPLOAD_TOKEN/MCP_SECRET_TOKEN — publicação HTTPS pulada (arquivo continua local).");
            return false;
        }

        using var content = new MultipartFormDataContent();
        foreach (var (name, value) in fields) content.Add(new StringContent(value), name);

        FileStream? stream = null;
        if (file is { } f)
        {
            stream = File.OpenRead(f.FilePath);
            var fileContent = new StreamContent(stream);
            fileContent.Headers.ContentType = new MediaTypeHeaderValue(f.ContentType);
            content.Add(fileContent, f.FieldName, f.FileName);
        }

        try
        {
            using var request = new HttpRequestMessage(HttpMethod.Post, $"{_apkUploadApiUrl}{path}") { Content = content };
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
            using var response = await _http.SendAsync(request, ctx.Token).ConfigureAwait(false);
            if (response.IsSuccessStatusCode) return true;
            var body = await response.Content.ReadAsStringAsync(ctx.Token).ConfigureAwait(false);
            ctx.WriteLine($"Falha upload HTTPS {path} (HTTP {(int)response.StatusCode}): {Truncate(body, 300)}");
            return false;
        }
        catch (Exception ex)
        {
            ctx.WriteLine($"Falha upload HTTPS {path}: {ex.Message}");
            return false;
        }
        finally
        {
            stream?.Dispose();
        }
    }

    private static string Truncate(string s, int max) => s.Length <= max ? s : s[..max];

    public async Task UploadAndroidOtaAsync(JobContext ctx, string localFile, string slug, string? versionName, string? buildNumber, bool force = false)
    {
        if (!File.Exists(localFile)) return;
        var slugified = Slugify(slug);
        if (slugified.Length == 0 || string.IsNullOrWhiteSpace(buildNumber) || !int.TryParse(buildNumber, out _))
        {
            return;
        }
        versionName = string.IsNullOrWhiteSpace(versionName) ? buildNumber : versionName;

        ctx.WriteLine($"☁️  Enviando OTA Android ({_apkUploadApiUrl}/android)...");
        var ok = await UploadMultipartAsync(ctx, "/android",
            [("slug", slugified), ("versionCode", buildNumber), ("versionName", versionName), ("force", force ? "true" : "false")],
            ("file", localFile, Path.GetFileName(localFile), "application/vnd.android.package-archive"));

        if (ok) ctx.WriteLine($"✅ OTA Android: {_apkPublicBaseUrl}/downloads/android/{slugified}/latest.json");
    }

    private async Task<string?> PublishClientIconAsync(JobContext ctx, string appId)
    {
        var dir = Path.Combine(_paths.Frontend, "clients", appId);
        var src = new[] { "icon.png", "icon-transparent.png" }
            .Select(f => Path.Combine(dir, f))
            .FirstOrDefault(File.Exists);
        if (src is null) return null;

        Directory.CreateDirectory(ApkIconsDir);
        var dest = Path.Combine(ApkIconsDir, $"{appId}.png");
        File.Copy(src, dest, overwrite: true);

        await UploadMultipartAsync(ctx, "/icon", [], ("file", dest, $"{appId}.png", "image/png"));
        return $"{_apkPublicBaseUrl}/downloads/icons/{appId}.png";
    }

    private async Task UploadManifestAsync(JobContext ctx)
    {
        if (!File.Exists(ApkManifestPath)) return;
        var token = ResolveUploadToken();
        if (token is null) return;
        try
        {
            var json = await File.ReadAllTextAsync(ApkManifestPath, ctx.Token);
            using var request = new HttpRequestMessage(HttpMethod.Put, $"{_apkUploadApiUrl}/manifest")
            {
                Content = new StringContent(json, System.Text.Encoding.UTF8, "application/json"),
            };
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
            using var response = await _http.SendAsync(request, ctx.Token);
            ctx.WriteLine(response.IsSuccessStatusCode
                ? "✅ Manifest sincronizado na VPS"
                : $"Manifest HTTPS falhou (HTTP {(int)response.StatusCode})");
        }
        catch (Exception ex)
        {
            ctx.WriteLine($"Manifest HTTPS falhou: {ex.Message}");
        }
    }

    private void UpsertManifestEntry(ApkManifestEntry entry)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(ApkManifestPath)!);
        JsonDocument? existing = null;
        var apps = new List<JsonElement>();
        if (File.Exists(ApkManifestPath))
        {
            try
            {
                existing = JsonDocument.Parse(File.ReadAllText(ApkManifestPath));
                if (existing.RootElement.TryGetProperty("apps", out var appsEl) && appsEl.ValueKind == JsonValueKind.Array)
                {
                    apps = appsEl.EnumerateArray().Where(e => e.GetProperty("id").GetString() != entry.Id).ToList();
                    var previous = existing.RootElement.GetProperty("apps").EnumerateArray()
                        .FirstOrDefault(e => e.GetProperty("id").GetString() == entry.Id);
                    if (entry.Logo is null && previous.ValueKind == JsonValueKind.Object &&
                        previous.TryGetProperty("logo", out var logoEl) && logoEl.ValueKind == JsonValueKind.String)
                    {
                        entry.Logo = logoEl.GetString();
                    }
                }
            }
            catch
            {
                // manifest corrompido — recria do zero
            }
        }

        var entryJson = JsonSerializer.SerializeToElement(entry, new JsonSerializerOptions { DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull });
        var merged = apps.Append(entryJson)
            .OrderByDescending(e => e.TryGetProperty("featured", out var f) && f.GetBoolean())
            .ThenByDescending(e => e.TryGetProperty("updatedAt", out var u) && DateTimeOffset.TryParse(u.GetString(), out var dt) ? dt : DateTimeOffset.MinValue)
            .ToList();

        using var stream = File.Create(ApkManifestPath);
        using var writer = new Utf8JsonWriter(stream, new JsonWriterOptions { Indented = true });
        writer.WriteStartObject();
        writer.WriteString("updatedAt", DateTime.UtcNow.ToString("o"));
        writer.WritePropertyName("apps");
        writer.WriteStartArray();
        foreach (var app in merged) app.WriteTo(writer);
        writer.WriteEndArray();
        writer.WriteEndObject();
        existing?.Dispose();
    }

    public async Task<bool> PublishApkForDownloadAsync(
        JobContext ctx, string sourceApk, string appId, string displayName,
        string? versionName, string? buildNumber, string? abiLabel, bool featured)
    {
        if (!File.Exists(sourceApk))
        {
            ctx.WriteLine($"APK não publicado (arquivo ausente): {sourceApk}");
            return false;
        }

        appId = Slugify(appId);
        Directory.CreateDirectory(ApkDownloadsDir);

        var filename = abiLabel is { Length: > 0 } ? $"{appId}-{abiLabel}.apk" : $"{appId}.apk";
        var destPath = Path.Combine(ApkDownloadsDir, filename);
        File.Copy(sourceApk, destPath, overwrite: true);

        var sizeBytes = new FileInfo(sourceApk).Length;
        var publicFile = $"{_apkPublicBaseUrl}/downloads/apks/{filename}";
        var logoUrl = await PublishClientIconAsync(ctx, appId);

        var entry = new ApkManifestEntry
        {
            Id = abiLabel is { Length: > 0 } ? $"{appId}-{abiLabel}" : appId,
            Slug = appId,
            Name = displayName,
            File = publicFile,
            VersionName = versionName,
            BuildNumber = buildNumber,
            Abi = abiLabel,
            SizeBytes = sizeBytes,
            Featured = featured,
            Logo = logoUrl,
        };
        UpsertManifestEntry(entry);
        ctx.WriteLine($"APK publicado local: {destPath}");

        await UploadMultipartAsync(ctx, "/apk",
            [("filename", filename), ("entry", JsonSerializer.Serialize(entry))],
            ("file", destPath, filename, "application/vnd.android.package-archive"));

        if (string.IsNullOrEmpty(abiLabel) && !string.IsNullOrEmpty(buildNumber))
        {
            await UploadAndroidOtaAsync(ctx, destPath, appId, versionName, buildNumber);
        }

        return true;
    }

    /// <summary>Porta publish_apk_outputs (apk_downloads.sh:346-446), simplificada: publica sempre
    /// 1 APK "principal" (prefere arm64-v8a; sem a opção APK_PUBLISH_ALL_ABIS do bash).</summary>
    public async Task<bool> PublishApkOutputsAsync(
        JobContext ctx, string outputDir, string appId, string displayName,
        string? flavor, string? versionName, string? buildNumber, bool featured)
    {
        if (!Directory.Exists(outputDir)) return false;

        string? chosen = null;
        if (!string.IsNullOrEmpty(flavor))
        {
            var arm64 = Path.Combine(outputDir, $"app-{flavor}-arm64-v8a-release.apk");
            var fat = Path.Combine(outputDir, $"app-{flavor}-release.apk");
            if (File.Exists(arm64)) chosen = arm64;
            else if (File.Exists(fat)) chosen = fat;
            else chosen = Directory.EnumerateFiles(outputDir, $"app-{flavor}*-release.apk").OrderBy(f => f).FirstOrDefault();
        }

        chosen ??= new[] { "app-release.apk", "app-arm64-v8a-release.apk" }
            .Select(f => Path.Combine(outputDir, f)).FirstOrDefault(File.Exists);
        chosen ??= Directory.EnumerateFiles(outputDir, "*.apk").FirstOrDefault();

        if (chosen is null)
        {
            ctx.WriteLine("Nenhum APK encontrado pra publicar.");
            return false;
        }

        var published = await PublishApkForDownloadAsync(ctx, chosen, appId, displayName, versionName, buildNumber, null, featured);
        if (published)
        {
            await UploadManifestAsync(ctx);
            var slug = Slugify(appId);
            ctx.WriteLine($"📲 /baixar (site): {_apkPublicBaseUrl}/downloads/apks/{slug}.apk");
            if (!string.IsNullOrEmpty(buildNumber))
                ctx.WriteLine($"📲 Feed OTA: {_apkPublicBaseUrl}/downloads/android/{slug}/latest.json");
        }
        return published;
    }
}
