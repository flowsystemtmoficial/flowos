using System.Net.Http;
using System.Text.Json;
using Microsoft.Extensions.Configuration;

namespace FgaDashboard.App.Services;

public sealed class FitflowBackend(HttpClient http, IConfiguration config)
{
    private readonly string _baseUrl = (config["Api:VpsApiUrl"] ?? "https://api.fgaos.com.br").TrimEnd('/');

    public async Task<FitflowClient[]> LoadAsync(CancellationToken token)
    {
        using var response = await http.GetAsync($"{_baseUrl}/api/fitflow/organizations", token);
        response.EnsureSuccessStatusCode();
        using var document = JsonDocument.Parse(await response.Content.ReadAsStringAsync(token));
        return ParseClients(document.RootElement);
    }

    public static FitflowClient[] ParseClients(JsonElement root)
    {
        var organizations = root.GetProperty("organizations");
        return organizations.EnumerateArray()
            .Select(org => new FitflowClient(
                org.GetProperty("slug").GetString()?.Trim().ToLowerInvariant() ?? "",
                org.GetProperty("name").GetString() ?? "", null))
            .Where(client => FitflowClients.IsValidSlug(client.Slug))
            .DistinctBy(client => client.Slug)
            .OrderBy(client => client.Name)
            .ToArray();
    }

    public async Task<Dictionary<string, string>> LoadDefinesAsync(string slug, CancellationToken token)
    {
        using var response = await http.GetAsync(
            $"{_baseUrl}/api/fitflow/whitelabel/config?slug={Uri.EscapeDataString(slug)}", token);
        response.EnsureSuccessStatusCode();
        using var document = JsonDocument.Parse(await response.Content.ReadAsStringAsync(token));
        var defines = new Dictionary<string, string> { ["ORG_SLUG"] = slug, ["SERVER_URL"] = _baseUrl };
        foreach (var key in new[] { "app_name", "primary_color", "secondary_color", "logo_url" })
        {
            if (document.RootElement.TryGetProperty(key, out var value) && value.ValueKind == JsonValueKind.String)
                defines[key.ToUpperInvariant()] = value.GetString() ?? "";
        }
        return defines;
    }
}
