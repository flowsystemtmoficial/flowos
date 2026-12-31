using System.IO;
using System.Text.Json;
using GrillFlow.Core.Config;
using Microsoft.Extensions.Options;

namespace GrillFlow.App.Services;

public enum PrinterMode
{
    Windows = 0,
    EscPosTcp = 1,
}

public sealed class PrinterSettings
{
    public PrinterMode Mode { get; set; } = PrinterMode.Windows;
    public string? WindowsPrinterName { get; set; }
    public string TcpHost { get; set; } = "127.0.0.1";
    public int TcpPort { get; set; } = 9100;
    public bool AutoPrintKitchen { get; set; } = false;

    /// <summary>Este PC imprime o que o app do garçom manda (fila do servidor).</summary>
    public bool PrintRemoteOrders { get; set; } = true;

    /// <summary>Ao registrar um pedido: null = perguntar, true = imprimir sempre, false = nunca.</summary>
    public bool? PrintOrderOnClose { get; set; }
}

public sealed class PrinterSettingsService
{
    private readonly string _path;
    private readonly object _gate = new();

    public PrinterSettingsService(IOptions<ApiOptions> apiOptions)
    {
        var slug = string.IsNullOrWhiteSpace(apiOptions.Value.OrgSlug) ? "default" : apiOptions.Value.OrgSlug;
        var dir = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "GrillFlow",
            slug);
        Directory.CreateDirectory(dir);
        _path = Path.Combine(dir, "printer.json");
        Settings = Load();
    }

    public PrinterSettings Settings { get; private set; }

    public event Action? Changed;

    public string FilePath => _path;

    /// <summary>Relê o arquivo (ex.: depois de restaurar um backup).</summary>
    public void Reload()
    {
        lock (_gate)
            Settings = Load();
        Changed?.Invoke();
    }

    public void Save(PrinterSettings settings)
    {
        lock (_gate)
        {
            Settings = settings;
            var json = JsonSerializer.Serialize(settings, new JsonSerializerOptions { WriteIndented = true });
            File.WriteAllText(_path, json);
        }
        Changed?.Invoke();
    }

    private PrinterSettings Load()
    {
        try
        {
            if (!File.Exists(_path)) return new PrinterSettings();
            var json = File.ReadAllText(_path);
            return JsonSerializer.Deserialize<PrinterSettings>(json) ?? new PrinterSettings();
        }
        catch
        {
            return new PrinterSettings();
        }
    }
}
