using System.IO;
using System.Text.Json;
using System.Windows;
using System.Windows.Media;
using GrillFlow.Core.Api;
using GrillFlow.Core.Logging;

namespace GrillFlow.App.Services;

/// <summary>
/// Design System do Growth Restaurante (Triforce › Marca), aplicação "pdv".
/// Aplicar antes de criar as telas: os estilos usam StaticResource.
/// Sem nada salvo, o PDV fica como está em Themes/Colors.xaml.
/// </summary>
public sealed class DesignTokensService
{
    private const string Ecosystem = "growth_restaurante";
    private const string App = "pdv";

    private static readonly string CachePath = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "GrillFlow", "design_system.json");

    private readonly ConvexClient _client;

    public DesignTokensService(ConvexClient client) => _client = client;

    /// <summary>Fonte do texto escolhida, ou null para manter a padrão.</summary>
    public string? BodyFont { get; private set; }

    /// <param name="whiteLabel">Cliente com marca própria mantém as cores primária e secundária.</param>
    public async Task LoadAndApplyAsync(bool whiteLabel)
    {
        // Com cache, abre sem esperar a rede; o que vier do servidor vale na próxima abertura.
        var json = ReadCache();
        if (json == null) json = await FetchAsync();
        else _ = FetchAsync();
        if (string.IsNullOrWhiteSpace(json)) return;

        try
        {
            using var doc = JsonDocument.Parse(json);
            Apply(doc.RootElement, whiteLabel);
        }
        catch (Exception ex)
        {
            AppLog.Warn("DesignSystem", "Design System não aplicado", ex);
        }
    }

    /// <summary>JSON salvo no servidor ("" quando não há nada), ou null se não deu para buscar.</summary>
    private async Task<string?> FetchAsync()
    {
        try
        {
            using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(5));
            var config = await _client.QueryAsync<JsonElement>(
                "system:getConfigByEcosystem", new { ecosystem = Ecosystem }, timeout.Token);
            if (config.ValueKind != JsonValueKind.Object) return null;

            var json = config.TryGetProperty("designSystem", out var system) && system.ValueKind == JsonValueKind.Object
                ? system.GetRawText()
                : "";
            Directory.CreateDirectory(Path.GetDirectoryName(CachePath)!);
            await File.WriteAllTextAsync(CachePath, json);
            return json;
        }
        catch (Exception ex)
        {
            AppLog.Warn("DesignSystem", "Não foi possível buscar o Design System", ex);
            return null;
        }
    }

    private static string? ReadCache()
    {
        try
        {
            return File.Exists(CachePath) ? File.ReadAllText(CachePath) : null;
        }
        catch (Exception)
        {
            return null;
        }
    }

    private void Apply(JsonElement root, bool whiteLabel)
    {
        var basis = Child(root, "base");
        var app = Child(Child(root, "apps"), App);

        // O ajuste do PDV vence a base; campo ausente herda.
        string? Value(string group, string key) => Text(Child(app, group), key) ?? Text(Child(basis, group), key);

        // O PDV tem muitos fundos escuros fixos: no modo claro, mudar texto e fundo deixaria telas ilegíveis.
        var light = (Text(app, "mode") ?? Text(basis, "mode")) == "light";

        if (!whiteLabel)
        {
            SetColor("Accent", Value("colors", "primary"));
            SetColor("AccentAmber", Value("colors", "secondary"));
        }

        if (!light)
        {
            SetColor("BgDeep", Value("colors", "background"));
            SetColor("BgPanel", Value("colors", "surface"));
            SetColor("TextPrimary", Value("colors", "text"));
            SetColor("TextMuted", Value("colors", "textMuted"));
        }

        SetRadius("PdvButtonRadius", app, basis, "button");
        SetRadius("PdvInputRadius", app, basis, "input");
        SetRadius("PdvCardRadius", app, basis, "card");

        BodyFont = Value("fonts", "body");
    }

    private static JsonElement Child(JsonElement element, string name) =>
        element.ValueKind == JsonValueKind.Object && element.TryGetProperty(name, out var child) ? child : default;

    private static string? Text(JsonElement element, string name)
    {
        var child = Child(element, name);
        return child.ValueKind == JsonValueKind.String && !string.IsNullOrWhiteSpace(child.GetString())
            ? child.GetString()
            : null;
    }

    /// <summary>Troca a cor de "{name}Color" e "{name}Brush", preservando a transparência original.</summary>
    private static void SetColor(string name, string? hex)
    {
        if (hex is not { Length: 6 }) return;
        var resources = Application.Current.Resources;
        if (resources[$"{name}Brush"] is not SolidColorBrush brush) return;

        var rgb = (Color)ColorConverter.ConvertFromString($"#{hex}");
        var color = Color.FromArgb(brush.Color.A, rgb.R, rgb.G, rgb.B);
        resources[$"{name}Color"] = color;

        // Mudar o próprio pincel alcança os estilos que já o referenciam.
        if (brush.IsFrozen) resources[$"{name}Brush"] = new SolidColorBrush(color);
        else brush.Color = color;
    }

    private static void SetRadius(string resourceKey, JsonElement app, JsonElement basis, string name)
    {
        var value = Child(Child(app, "radius"), name);
        if (value.ValueKind != JsonValueKind.Number) value = Child(Child(basis, "radius"), name);
        if (value.ValueKind != JsonValueKind.Number || !value.TryGetInt32(out var radius)) return;
        Application.Current.Resources[resourceKey] = new CornerRadius(Math.Clamp(radius, 0, 32));
    }
}
