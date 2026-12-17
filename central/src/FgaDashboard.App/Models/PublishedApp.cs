using System.Globalization;

namespace FgaDashboard.App.Models;

public sealed record PublishedApp(string Slug, string Name, string Platform, string Version,
    string Build, DateTimeOffset? UpdatedAt, long SizeBytes, Uri? DownloadUrl)
{
    public string VersionLabel => string.IsNullOrWhiteSpace(Version) ? "Não informada" : $"v{Version}";
    public string BuildLabel => string.IsNullOrWhiteSpace(Build) ? "Build não informada" : $"Build {Build}";
    public string PublishedLabel => UpdatedAt is { } date
        ? TimeZoneInfo.ConvertTime(date, TimeZoneInfo.FindSystemTimeZoneById("E. South America Standard Time"))
            .ToString("dd/MM/yyyy · HH:mm", CultureInfo.GetCultureInfo("pt-BR"))
        : "Data não informada";
    public string SizeLabel => SizeBytes > 0 ? $"{SizeBytes / 1048576d:0.#} MB" : "Tamanho não informado";
    public bool? FileAvailable { get; init; }
    public string AvailabilityLabel => FileAvailable switch
    {
        false => "Arquivo indisponível",
        null => "Link não verificado",
        _ => "",
    };
    public string DownloadButtonLabel => FileAvailable == false ? "Indisponível" : "Baixar ↗";
    public bool CanDownload => DownloadUrl is not null && FileAvailable != false;
}
