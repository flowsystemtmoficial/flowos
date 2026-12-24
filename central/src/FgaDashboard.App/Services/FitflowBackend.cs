using System.Net.Http;
using System.Text.Json;
using Microsoft.Extensions.Configuration;

namespace FgaDashboard.App.Services;

/// <summary>
/// Backend white-label dos produtos que rodam por cliente cadastrado na VPS.
/// FitFlow e ImobGrowth expõem o mesmo contrato: <c>/api/{produto}/organizations</c> e
/// <c>/api/{produto}/whitelabel/config?slug=</c>.
/// </summary>
public sealed class FitflowBackend(HttpClient http, IConfiguration config)
{
    private readonly string _baseUrl = (config["Api:VpsApiUrl"] ?? "https://api.fgaos.com.br").TrimEnd('/');

    /// <summary>Produtos do catálogo que rodam em modo white-label por cliente.</summary>
    public static bool IsWhiteLabelProduct(string moduleKey) =>
        moduleKey is "fitflow" or "imobgrowth" or "barber" or "grillflow" or "autoflow";

    /// <summary>Nome do produto na API da VPS (<c>/api/{produto}/...</c>) para a chave do módulo do catálogo.</summary>
    public static string BackendProduct(string moduleKey) => moduleKey switch
    {
        "barber" => "barberflow",
        "grillflow-pdv" => "grillflow",
        _ => moduleKey,
    };

    /// <summary>Ações que pedem o cliente antes de rodar. No ImobGrowth o cliente é opcional (vazio = app padrão).</summary>
    public static bool AsksClient(string moduleKey, string actionKey) =>
        (moduleKey == "fitflow" && actionKey == "run") ||
        (moduleKey == "grillflow-pdv" && actionKey is "run" or "publish" or "pack" or "upload") ||
        (moduleKey == "imobgrowth" && actionKey is "run" or "web" or "apk" or "apk-fast" or "apk-cloud");

    public Task<FitflowClient[]> LoadAsync(CancellationToken token) => LoadAsync("fitflow", token);

    public async Task<FitflowClient[]> LoadAsync(string product, CancellationToken token)
    {
        product = BackendProduct(product);
        using var response = await http.GetAsync($"{_baseUrl}/api/{product}/organizations", token);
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

    public Task<Dictionary<string, string>> LoadDefinesAsync(string slug, CancellationToken token) =>
        LoadDefinesAsync("fitflow", slug, token);

    public async Task<Dictionary<string, string>> LoadDefinesAsync(string product, string slug, CancellationToken token)
    {
        product = BackendProduct(product);
        using var response = await http.GetAsync(
            $"{_baseUrl}/api/{product}/whitelabel/config?slug={Uri.EscapeDataString(slug)}", token);
        response.EnsureSuccessStatusCode();
        using var document = JsonDocument.Parse(await response.Content.ReadAsStringAsync(token));
        return ParseDefines(product, slug, _baseUrl, document.RootElement);
    }

    /// <summary>Converte a resposta de <c>whitelabel/config</c> em chaves de <c>--dart-define</c>.</summary>
    public static Dictionary<string, string> ParseDefines(string product, string slug, string serverUrl, JsonElement root)
    {
        var defines = new Dictionary<string, string> { ["ORG_SLUG"] = slug, ["SERVER_URL"] = serverUrl };
        var keys = product == "imobgrowth"
            ? new[] { "app_name", "primary_color", "secondary_color", "logo_url", "login_video_url", "theme_mode" }
            : new[] { "app_name", "primary_color", "secondary_color", "logo_url" };
        foreach (var key in keys)
        {
            if (root.TryGetProperty(key, out var value) && value.ValueKind == JsonValueKind.String)
                defines[key.ToUpperInvariant()] = value.GetString() ?? "";
        }
        return defines;
    }
}
