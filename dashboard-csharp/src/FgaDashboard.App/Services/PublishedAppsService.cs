using System.Net;
using System.Net.Http;
using System.Text.Json;
using FgaDashboard.App.Models;
using Microsoft.Extensions.Configuration;

namespace FgaDashboard.App.Services;

public sealed record PublishedAppsResult(PublishedApp[] Apps, string? Warning);

public sealed class PublishedAppsService(HttpClient http, IConfiguration config)
{
    private readonly Uri _baseUri = new((config["Api:VpsApiUrl"] ?? "https://api.fgaos.com.br").TrimEnd('/') + "/");

    public async Task<PublishedAppsResult> LoadAsync(CancellationToken token)
    {
        var androidTask = LoadManifestAsync("downloads/manifest.json", "Android", token);
        var windowsTask = LoadManifestAsync("downloads/windows-manifest.json", "Windows", token);
        var results = await Task.WhenAll(androidTask, windowsTask);
        var apps = results.SelectMany(result => result.Apps).OrderBy(app => app.Name).ThenBy(app => app.Platform).ToArray();
        using var limiter = new SemaphoreSlim(4);
        var verified = await Task.WhenAll(apps.Select(async app =>
        {
            await limiter.WaitAsync(token);
            try { return await VerifyDownloadAsync(app, token); }
            finally { limiter.Release(); }
        }));
        var warnings = results.Where(result => result.Warning is not null).Select(result => result.Warning).ToList();
        var unavailable = verified.Count(app => app.FileAvailable == false);
        if (unavailable > 0) warnings.Add(unavailable == 1
            ? "1 arquivo listado está indisponível para download."
            : $"{unavailable} arquivos listados estão indisponíveis para download.");
        if (verified.Any(app => app.FileAvailable is null)) warnings.Add("Alguns links não puderam ser verificados. Tente atualizar.");
        return new(verified, string.Join(" ", warnings));
    }

    private async Task<PublishedApp> VerifyDownloadAsync(PublishedApp app, CancellationToken token)
    {
        if (app.DownloadUrl is null) return app with { FileAvailable = false };
        try
        {
            using var request = new HttpRequestMessage(HttpMethod.Head, app.DownloadUrl);
            using var response = await http.SendAsync(request, HttpCompletionOption.ResponseHeadersRead, token);
            return app with { FileAvailable = response.IsSuccessStatusCode ? true :
                response.StatusCode is HttpStatusCode.NotFound or HttpStatusCode.Gone ? false : null };
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException)
        {
            token.ThrowIfCancellationRequested();
            return app with { FileAvailable = null };
        }
    }

    private async Task<PublishedAppsResult> LoadManifestAsync(string path, string platform, CancellationToken token)
    {
        try
        {
            using var request = new HttpRequestMessage(HttpMethod.Get, new Uri(_baseUri, path));
            request.Headers.CacheControl = new() { NoCache = true };
            using var response = await http.SendAsync(request, token);
            if (response.StatusCode == HttpStatusCode.NotFound)
                return new([], $"Nenhum catálogo de downloads {platform} publicado.");
            response.EnsureSuccessStatusCode();
            using var document = JsonDocument.Parse(await response.Content.ReadAsStringAsync(token));
            return new(ParseManifest(document.RootElement, platform, _baseUri), null);
        }
        catch (Exception ex) when (ex is HttpRequestException or JsonException or InvalidOperationException or TaskCanceledException)
        {
            token.ThrowIfCancellationRequested();
            return new([], $"Não foi possível consultar os downloads {platform}. Tente atualizar.");
        }
    }

    public static PublishedApp[] ParseManifest(JsonElement root, string platform, Uri baseUri)
    {
        if (!root.TryGetProperty("apps", out var apps) || apps.ValueKind != JsonValueKind.Array)
            throw new JsonException("Catálogo de downloads inválido.");
        return apps.EnumerateArray().Where(app => app.ValueKind == JsonValueKind.Object).Select(app =>
        {
            var slug = Read(app, "slug", Read(app, "id"));
            var name = Read(app, "name");
            var file = platform == "Windows" ? Read(app, "setupUrl", Read(app, "file")) : Read(app, "file");
            Uri? url = Uri.TryCreate(baseUri, file, out var parsed) && file.Length > 0 &&
                parsed.Scheme is "https" or "http" ? parsed : null;
            DateTimeOffset? updated = DateTimeOffset.TryParse(Read(app, "updatedAt"), out var date) ? date : null;
            long.TryParse(Read(app, "sizeBytes"), out var size);
            return new PublishedApp(slug, string.IsNullOrWhiteSpace(name) ? slug : name, platform,
                Read(app, "versionName", Read(app, "version")), Read(app, "buildNumber", Read(app, "versionCode")), updated, size, url);
        }).Where(app => app.Slug.Length > 0).ToArray();
    }

    private static string Read(JsonElement root, string key, string fallback = "") =>
        root.TryGetProperty(key, out var value) && value.ValueKind is JsonValueKind.String or JsonValueKind.Number
            && !string.IsNullOrWhiteSpace(value.ToString()) ? value.ToString() : fallback;
}
