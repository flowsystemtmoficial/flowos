using System.IO;
using System.Net.Http;
using System.Security.Cryptography;
using System.Text;
using System.Windows.Media.Imaging;
using GrillFlow.Core.Logging;

namespace GrillFlow.App.Services;

/// <summary>Fotos dos operadores guardadas em disco, para a tela de entrada funcionar sem internet.</summary>
public static class AvatarCache
{
    private static readonly HttpClient Http = new() { Timeout = TimeSpan.FromSeconds(10) };

    /// <summary>Foto que já está no computador (ou embutida como data:); null se ainda não há.</summary>
    public static BitmapImage? Read(string? photo)
    {
        if (string.IsNullOrWhiteSpace(photo)) return null;
        try
        {
            if (photo.StartsWith("data:", StringComparison.OrdinalIgnoreCase))
                return Decode(Convert.FromBase64String(photo[(photo.IndexOf(',') + 1)..]));

            var path = PathFor(photo);
            return File.Exists(path) ? Decode(File.ReadAllBytes(path)) : null;
        }
        catch (Exception ex)
        {
            AppLog.Warn("Avatar", "Foto do operador ilegível", ex);
            return null;
        }
    }

    public static async Task<BitmapImage?> DownloadAsync(string? photo)
    {
        var url = BrandingService.NormalizeMediaUrl(photo);
        if (url == null || url.StartsWith("data:", StringComparison.OrdinalIgnoreCase)) return null;
        try
        {
            var bytes = await Http.GetByteArrayAsync(url);
            var image = Decode(bytes);
            var path = PathFor(photo!);
            Directory.CreateDirectory(Path.GetDirectoryName(path)!);
            await File.WriteAllBytesAsync(path, bytes);
            return image;
        }
        catch (Exception ex)
        {
            AppLog.Warn("Avatar", "Não foi possível baixar a foto do operador", ex);
            return null;
        }
    }

    private static string PathFor(string photo) => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "GrillFlow", "avatars",
        Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(photo)))[..16]);

    private static BitmapImage Decode(byte[] bytes)
    {
        using var stream = new MemoryStream(bytes);
        var image = new BitmapImage();
        image.BeginInit();
        image.CacheOption = BitmapCacheOption.OnLoad;
        image.DecodePixelWidth = 192;
        image.StreamSource = stream;
        image.EndInit();
        image.Freeze();
        return image;
    }
}
