namespace GrillFlow.Core;

/// <summary>Normaliza URLs de mídia do GrillFlow (uploads / IP legado / asset Flutter).</summary>
public static class MediaUrl
{
    public static string? Normalize(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw)) return null;
        var url = raw.Trim();

        // Biblioteca embutida do Flutter — sem arquivo local no desktop.
        if (url.StartsWith("asset:", StringComparison.OrdinalIgnoreCase))
            return null;

        url = url.Replace("http://167.172.136.42:4000", "https://api.fgaos.com.br", StringComparison.OrdinalIgnoreCase);
        url = url.Replace("https://167.172.136.42:4000", "https://api.fgaos.com.br", StringComparison.OrdinalIgnoreCase);
        url = url.Replace("http://167.172.136.42", "https://api.fgaos.com.br", StringComparison.OrdinalIgnoreCase);
        url = url.Replace("https://167.172.136.42", "https://api.fgaos.com.br", StringComparison.OrdinalIgnoreCase);

        if (url.StartsWith("/uploads/", StringComparison.OrdinalIgnoreCase) || url.StartsWith('/'))
            return "https://api.fgaos.com.br" + url;

        if (url.StartsWith("uploads/", StringComparison.OrdinalIgnoreCase))
            return "https://api.fgaos.com.br/" + url;

        if (url.StartsWith("http://api.fgaos.com.br", StringComparison.OrdinalIgnoreCase))
            return "https://" + url["http://".Length..];

        if (Uri.TryCreate(url, UriKind.Absolute, out var abs) &&
            (abs.Scheme == Uri.UriSchemeHttp || abs.Scheme == Uri.UriSchemeHttps))
            return abs.AbsoluteUri;

        return null;
    }
}
