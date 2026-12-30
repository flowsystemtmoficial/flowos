using System.IO;
using System.Net.Http;
using System.Text.Json;
using System.Text.Json.Serialization;
using System.Windows;
using System.Windows.Media.Imaging;
using GrillFlow.Core.Config;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Options;

namespace GrillFlow.App.Services;

public sealed class WhitelabelConfig
{
    [JsonPropertyName("org_slug")]
    public string OrgSlug { get; set; } = "";

    [JsonPropertyName("app_name")]
    public string AppName { get; set; } = "GrillFlow";

    [JsonPropertyName("logo_url")]
    public string? LogoUrl { get; set; }

    [JsonPropertyName("login_video_url")]
    public string? LoginVideoUrl { get; set; }

    [JsonPropertyName("primary_color")]
    public string? PrimaryColor { get; set; }

    [JsonPropertyName("secondary_color")]
    public string? SecondaryColor { get; set; }

    [JsonPropertyName("support_whatsapp")]
    public string? SupportWhatsapp { get; set; }
}

public sealed class BrandingService
{
    private readonly HttpClient _http;
    private readonly ApiOptions _api;
    private readonly IConfiguration _config;

    public BrandingService(HttpClient http, IOptions<ApiOptions> api, IConfiguration config)
    {
        _http = http;
        _api = api.Value;
        _config = config;
        _http.Timeout = TimeSpan.FromSeconds(45);
    }

    public string AppName { get; private set; } = "GrillFlow";
    public string OrgSlug { get; private set; } = "";
    public string? LogoUrl { get; private set; }
    public string? LoginVideoUrl { get; private set; }
    public string? LocalLogoPath { get; private set; }
    public string? LocalVideoPath { get; private set; }
    public BitmapImage? LogoImage { get; private set; }
    public string? LastError { get; private set; }
    public string? SupportWhatsapp { get; private set; }

    public event Action? Changed;

    public async Task LoadAsync(CancellationToken ct = default)
    {
        LastError = null;
        OrgSlug = FirstNonEmpty(_api.OrgSlug, _config["Api:OrgSlug"])?.Trim() ?? "";
        AppName = string.IsNullOrWhiteSpace(OrgSlug) ? "GrillFlow" : OrgSlug;
        LogoUrl = null;
        LoginVideoUrl = null;
        LogoImage = null;
        LocalLogoPath = null;
        LocalVideoPath = null;

        if (string.IsNullOrWhiteSpace(OrgSlug) ||
            string.Equals(OrgSlug, "grillflow", StringComparison.OrdinalIgnoreCase))
        {
            // Sem white-label: GrillFlow genérico (sem vídeo Agenda OS incorreto)
            AppName = "GrillFlow";
            Notify();
            return;
        }

        var cachePath = ConfigCachePath();
        var cached = ReadCachedConfig(cachePath);
        if (cached != null)
        {
            // Abre com o que já está no disco (funciona sem internet) e atualiza em segundo plano.
            ApplyConfig(cached);
            TryApplyLocalClientConfig();
            await CacheLogoAsync(ct, download: false).ConfigureAwait(false);
            await CacheVideoAsync(ct, download: false).ConfigureAwait(false);
            Notify();
            _ = Task.Run(() => RefreshAsync(cachePath, hasCache: true, CancellationToken.None));
            return;
        }

        await RefreshAsync(cachePath, hasCache: false, ct).ConfigureAwait(false);
    }

    private async Task RefreshAsync(string cachePath, bool hasCache, CancellationToken ct)
    {
        var fetched = false;
        // 1) API white-label
        try
        {
            var baseUrl = FirstNonEmpty(_api.BaseUrl, _config["Api:BaseUrl"], "https://api.fgaos.com.br")!
                .TrimEnd('/');
            var url = $"{baseUrl}/api/grillflow/whitelabel/config?slug={Uri.EscapeDataString(OrgSlug)}";
            using var resp = await _http.GetAsync(url, ct).ConfigureAwait(false);
            if (resp.IsSuccessStatusCode)
            {
                var json = await resp.Content.ReadAsStringAsync(ct).ConfigureAwait(false);
                ApplyConfig(JsonSerializer.Deserialize<WhitelabelConfig>(json));
                fetched = true;
                Directory.CreateDirectory(Path.GetDirectoryName(cachePath)!);
                await File.WriteAllTextAsync(cachePath, json, ct).ConfigureAwait(false);
            }
            else
            {
                LastError = $"Whitelabel HTTP {(int)resp.StatusCode}";
            }
        }
        catch (Exception ex)
        {
            LastError = ex.Message;
        }

        // Sem resposta, o que veio do cache continua valendo.
        if (!fetched && hasCache) return;

        // 2) Sempre complementa com clients/<slug>/config.json (logo/vídeo/nome)
        TryApplyLocalClientConfig();

        await CacheLogoAsync(ct).ConfigureAwait(false);
        await CacheVideoAsync(ct).ConfigureAwait(false);

        Notify();
    }

    private string ConfigCachePath() => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "GrillFlow", "branding", $"{Uri.EscapeDataString(OrgSlug)}.json");

    private static WhitelabelConfig? ReadCachedConfig(string path)
    {
        try
        {
            return File.Exists(path)
                ? JsonSerializer.Deserialize<WhitelabelConfig>(File.ReadAllText(path))
                : null;
        }
        catch (Exception)
        {
            return null;
        }
    }

    private void ApplyConfig(WhitelabelConfig? cfg)
    {
        if (cfg == null) return;
        if (!string.IsNullOrWhiteSpace(cfg.AppName)) AppName = cfg.AppName.Trim();
        LogoUrl = NormalizeMediaUrl(cfg.LogoUrl);
        LoginVideoUrl = NormalizeMediaUrl(cfg.LoginVideoUrl);
        SupportWhatsapp = cfg.SupportWhatsapp;
        if (!string.IsNullOrWhiteSpace(cfg.OrgSlug)) OrgSlug = cfg.OrgSlug.Trim();
    }

    private void TryApplyLocalClientConfig()
    {
        try
        {
            var candidates = new[]
            {
                Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Desktop),
                    "flowos", "frontend", "clients", OrgSlug, "config.json"),
                Path.GetFullPath(Path.Combine(AppContext.BaseDirectory, "..", "..", "..", "..", "..",
                    "frontend", "clients", OrgSlug, "config.json")),
            };
            var path = candidates.FirstOrDefault(File.Exists);
            if (path == null) return;
            var cfg = JsonSerializer.Deserialize<WhitelabelConfig>(File.ReadAllText(path));
            if (cfg == null) return;
            if (!string.IsNullOrWhiteSpace(cfg.AppName) &&
                (string.IsNullOrWhiteSpace(AppName) || AppName == OrgSlug || AppName == "GrillFlow"))
            {
                AppName = cfg.AppName.Trim();
            }
            LogoUrl ??= NormalizeMediaUrl(cfg.LogoUrl);
            LoginVideoUrl ??= NormalizeMediaUrl(cfg.LoginVideoUrl);
        }
        catch
        {
            // ignore
        }
    }

    private void Notify()
    {
        var dispatcher = Application.Current?.Dispatcher;
        if (dispatcher == null || dispatcher.CheckAccess())
        {
            Changed?.Invoke();
            return;
        }
        dispatcher.Invoke(() => Changed?.Invoke());
    }

    public static string? NormalizeMediaUrl(string? url)
    {
        if (string.IsNullOrWhiteSpace(url)) return null;
        var u = url.Trim();
        u = u.Replace("http://167.172.136.42:4000", "https://api.fgaos.com.br", StringComparison.OrdinalIgnoreCase);
        u = u.Replace("https://167.172.136.42:4000", "https://api.fgaos.com.br", StringComparison.OrdinalIgnoreCase);
        u = u.Replace("http://167.172.136.42", "https://api.fgaos.com.br", StringComparison.OrdinalIgnoreCase);
        u = u.Replace("https://167.172.136.42", "https://api.fgaos.com.br", StringComparison.OrdinalIgnoreCase);
        if (u.StartsWith("http://api.fgaos.com.br", StringComparison.OrdinalIgnoreCase))
            u = "https://" + u["http://".Length..];
        if (u.StartsWith('/'))
            u = "https://api.fgaos.com.br" + u;
        else if (u.StartsWith("uploads/", StringComparison.OrdinalIgnoreCase))
            u = "https://api.fgaos.com.br/" + u;
        return u;
    }

    private async Task CacheLogoAsync(CancellationToken ct, bool download = true)
    {
        if (string.IsNullOrWhiteSpace(LogoUrl)) return;

        try
        {
            var cacheDir = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "GrillFlow", "logos");
            Directory.CreateDirectory(cacheDir);
            var ext = ".png";
            try
            {
                var pathExt = Path.GetExtension(new Uri(LogoUrl).AbsolutePath);
                if (!string.IsNullOrWhiteSpace(pathExt) && pathExt.Length <= 5) ext = pathExt;
            }
            catch { }

            var dest = Path.Combine(cacheDir, $"{OrgSlug}{ext}");
            if (!File.Exists(dest) || new FileInfo(dest).Length < 100)
            {
                if (!download) return;
                using var resp = await _http.GetAsync(LogoUrl, ct).ConfigureAwait(false);
                if (!resp.IsSuccessStatusCode)
                {
                    LastError = $"Logo HTTP {(int)resp.StatusCode}";
                    return;
                }
                await using var fs = File.Create(dest);
                await resp.Content.CopyToAsync(fs, ct).ConfigureAwait(false);
            }

            LocalLogoPath = dest;
            LogoImage = LoadBitmapOnUi(dest);
        }
        catch (Exception ex)
        {
            LastError = $"Logo: {ex.Message}";
            LogoImage = null;
        }
    }

    private async Task CacheVideoAsync(CancellationToken ct, bool download = true)
    {
        // Nunca usa grillflow_login.mp4 empacotado: é cópia errada do Agenda OS (calendário).
        // Só toca o vídeo do white-label do cliente (API ou clients/<slug>/config.json).
        if (string.IsNullOrWhiteSpace(LoginVideoUrl))
        {
            LocalVideoPath = null;
            return;
        }

        try
        {
            var cacheDir = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "GrillFlow", "videos");
            Directory.CreateDirectory(cacheDir);

            // Nome antigo (com .url ao lado): continua valendo para quem já baixou.
            var legacy = Path.Combine(cacheDir, $"{OrgSlug}_login.mp4");
            var meta = legacy + ".url";
            if (IsValidVideo(legacy)
                && File.Exists(meta)
                && string.Equals(File.ReadAllText(meta).Trim(), LoginVideoUrl, StringComparison.OrdinalIgnoreCase))
            {
                LocalVideoPath = legacy;
                return;
            }

            // Um arquivo por endereço: não sobrescreve o vídeo que está tocando.
            var hash = Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(
                System.Text.Encoding.UTF8.GetBytes(LoginVideoUrl)))[..8];
            var dest = Path.Combine(cacheDir, $"{OrgSlug}_login_{hash}.mp4");
            if (IsValidVideo(dest))
            {
                LocalVideoPath = dest;
                return;
            }
            if (!download) return;

            using var resp = await _http.GetAsync(LoginVideoUrl, ct).ConfigureAwait(false);
            if (!resp.IsSuccessStatusCode)
            {
                LastError = $"Vídeo HTTP {(int)resp.StatusCode}";
                return;
            }

            var partial = dest + ".tmp";
            await using (var fs = File.Create(partial))
            {
                await resp.Content.CopyToAsync(fs, ct).ConfigureAwait(false);
            }

            if (!IsValidVideo(partial))
            {
                LastError = "Vídeo de login inválido (arquivo muito pequeno)";
                return;
            }

            File.Move(partial, dest, overwrite: true);
            LocalVideoPath = dest;
        }
        catch (Exception ex)
        {
            LastError = $"Vídeo: {ex.Message}";
        }
    }

    private static bool IsValidVideo(string path) => File.Exists(path) && new FileInfo(path).Length > 100_000;

    private static BitmapImage? LoadBitmapOnUi(string path)
    {
        if (!File.Exists(path)) return null;

        BitmapImage? Create()
        {
            try
            {
                var bmp = new BitmapImage();
                bmp.BeginInit();
                bmp.CacheOption = BitmapCacheOption.OnLoad;
                bmp.CreateOptions = BitmapCreateOptions.IgnoreImageCache;
                bmp.UriSource = new Uri(path, UriKind.Absolute);
                bmp.EndInit();
                bmp.Freeze();
                return bmp;
            }
            catch
            {
                return null;
            }
        }

        var dispatcher = Application.Current?.Dispatcher;
        if (dispatcher == null || dispatcher.CheckAccess()) return Create();
        return dispatcher.Invoke(Create);
    }

    private static string? FirstNonEmpty(params string?[] values) =>
        values.FirstOrDefault(v => !string.IsNullOrWhiteSpace(v));
}
