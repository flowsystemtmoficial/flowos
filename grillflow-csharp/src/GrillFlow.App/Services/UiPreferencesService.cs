using System.IO;
using System.Text.Json;
using GrillFlow.Core.Config;
using Microsoft.Extensions.Options;

namespace GrillFlow.App.Services;

public sealed class UiPreferences
{
    public bool SidebarCollapsed { get; set; }
}

/// <summary>Preferências de interface do operador neste computador (menu lateral recolhido etc.).</summary>
public sealed class UiPreferencesService
{
    private readonly string _path;
    private readonly object _gate = new();

    public UiPreferencesService(IOptions<ApiOptions> apiOptions)
    {
        var slug = string.IsNullOrWhiteSpace(apiOptions.Value.OrgSlug) ? "default" : apiOptions.Value.OrgSlug;
        var dir = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "GrillFlow",
            slug);
        Directory.CreateDirectory(dir);
        _path = Path.Combine(dir, "ui.json");
        Preferences = Load();
    }

    public UiPreferences Preferences { get; private set; }

    public string FilePath => _path;

    /// <summary>Relê o arquivo (ex.: depois de restaurar um backup).</summary>
    public void Reload()
    {
        lock (_gate)
            Preferences = Load();
    }

    public void SetSidebarCollapsed(bool collapsed)
    {
        lock (_gate)
        {
            if (Preferences.SidebarCollapsed == collapsed) return;
            Preferences.SidebarCollapsed = collapsed;
            try
            {
                File.WriteAllText(_path, JsonSerializer.Serialize(Preferences));
            }
            catch
            {
                // preferência é só conforto: não derruba o PDV se o disco falhar
            }
        }
    }

    private UiPreferences Load()
    {
        try
        {
            if (!File.Exists(_path)) return new UiPreferences();
            return JsonSerializer.Deserialize<UiPreferences>(File.ReadAllText(_path)) ?? new UiPreferences();
        }
        catch
        {
            return new UiPreferences();
        }
    }
}
