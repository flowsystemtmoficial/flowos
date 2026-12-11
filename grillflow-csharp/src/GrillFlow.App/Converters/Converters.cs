using System.Collections.Concurrent;
using System.Globalization;
using System.IO;
using System.Net.Http;
using System.Windows;
using System.Windows.Data;
using System.Windows.Media.Imaging;
using GrillFlow.App.Services;
using GrillFlow.Core;

namespace GrillFlow.App.Converters;

public sealed class BoolToVisibilityConverter : IValueConverter
{
    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        value is true ? Visibility.Visible : Visibility.Collapsed;

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        value is Visibility.Visible;
}

public sealed class InverseBoolToVisibilityConverter : IValueConverter
{
    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        value is true ? Visibility.Collapsed : Visibility.Visible;

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        value is Visibility.Collapsed;
}

public sealed class InverseBoolConverter : IValueConverter
{
    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        value is not true;

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        value is not true;
}

public sealed class NullToVisibilityConverter : IValueConverter
{
    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        value == null || (value is string s && string.IsNullOrWhiteSpace(s))
            ? Visibility.Collapsed
            : Visibility.Visible;

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}

public sealed class CountToVisibilityConverter : IValueConverter
{
    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture)
    {
        var n = value switch
        {
            int i => i,
            long l => (int)l,
            _ => 0,
        };
        return n > 0 ? Visibility.Visible : Visibility.Collapsed;
    }

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}

public sealed class CurrencyConverter : IValueConverter
{
    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture)
    {
        if (value is decimal d) return d.ToString("C", new CultureInfo("pt-BR"));
        if (value is double dbl) return ((decimal)dbl).ToString("C", new CultureInfo("pt-BR"));
        if (value is int i) return ((decimal)i).ToString("C", new CultureInfo("pt-BR"));
        return value?.ToString() ?? "";
    }

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}

/// <summary>Status da mesa → Brush (livre/ocupada/fechando/agrupada).</summary>
public sealed class MesaStatusBrushConverter : IValueConverter
{
    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture)
    {
        var key = (value as string)?.Trim().ToLowerInvariant() ?? "livre";
        if (key.StartsWith("agrupada")) key = "agrupada";
        else if (key is "ocupada" or "aberta") key = "ocupada";
        else if (key is "fechando") key = "fechando";
        else key = "livre";

        var mode = parameter as string ?? "border";
        return (key, mode) switch
        {
            ("livre", "fill") => Brush("#1A14241A"),
            ("livre", _) => Brush("#FF4CAF50"),
            ("ocupada", "fill") => Brush("#28180C0C"),
            ("ocupada", _) => Brush("#FFE53935"),
            ("fechando", "fill") => Brush("#281A0E08"),
            ("fechando", _) => Brush("#FFFF4500"),
            ("agrupada", "fill") => Brush("#1A121214"),
            ("agrupada", _) => Brush("#FF6B6B6B"),
            _ => Brush("#FF4CAF50"),
        };
    }

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        throw new NotSupportedException();

    private static System.Windows.Media.SolidColorBrush Brush(string hex)
    {
        var b = (System.Windows.Media.SolidColorBrush)new System.Windows.Media.BrushConverter().ConvertFrom(hex)!;
        if (b.CanFreeze) b.Freeze();
        return b;
    }
}

/// <summary>
/// URL de foto do cardápio → BitmapImage (cache forte + OnLoad).
/// </summary>
public sealed class UrlToImageConverter : IValueConverter
{
    private static readonly ConcurrentDictionary<string, BitmapImage> Cache = new(StringComparer.OrdinalIgnoreCase);
    private static readonly ConcurrentDictionary<string, byte> InFlight = new(StringComparer.OrdinalIgnoreCase);
    private static readonly HttpClient Http = CreateHttp();

    private static HttpClient CreateHttp()
    {
        var c = new HttpClient { Timeout = TimeSpan.FromSeconds(15) };
        c.DefaultRequestHeaders.UserAgent.ParseAdd("GrillFlow-Desktop/1.0");
        return c;
    }

    public object? Convert(object? value, Type targetType, object? parameter, CultureInfo culture)
    {
        if (value is not string raw || string.IsNullOrWhiteSpace(raw)) return null;
        var url = MediaUrl.Normalize(raw) ?? BrandingService.NormalizeMediaUrl(raw);
        if (url is null) return null;

        if (Cache.TryGetValue(url, out var cached))
            return cached;

        var decodeWidth = 160;
        if (parameter is string p && int.TryParse(p, out var w) && w > 0)
            decodeWidth = w;

        // Dispara download em paralelo; tenta carga síncrona leve para a 1ª exibição.
        _ = PrefetchAsync(url, decodeWidth);

        try
        {
            return CreateFromUri(url, decodeWidth);
        }
        catch
        {
            return null;
        }
    }

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        throw new NotSupportedException();

    public static Task PrefetchManyAsync(IEnumerable<string?> urls, int decodeWidth = 160)
    {
        var list = urls
            .Select(u => MediaUrl.Normalize(u) ?? BrandingService.NormalizeMediaUrl(u))
            .Where(u => !string.IsNullOrWhiteSpace(u))
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .Cast<string>()
            .ToList();
        return Task.WhenAll(list.Select(u => PrefetchAsync(u, decodeWidth)));
    }

    public static async Task PrefetchAsync(string url, int decodeWidth = 160)
    {
        if (Cache.ContainsKey(url)) return;
        if (!InFlight.TryAdd(url, 0)) return;

        try
        {
            var bytes = await Http.GetByteArrayAsync(url).ConfigureAwait(false);
            if (bytes.Length < 32) return;

            var dispatcher = Application.Current?.Dispatcher;
            if (dispatcher == null) return;

            await dispatcher.InvokeAsync(() =>
            {
                if (Cache.ContainsKey(url)) return;
                try
                {
                    using var ms = new MemoryStream(bytes);
                    var bmp = new BitmapImage();
                    bmp.BeginInit();
                    bmp.StreamSource = ms;
                    bmp.DecodePixelWidth = decodeWidth;
                    bmp.CacheOption = BitmapCacheOption.OnLoad;
                    bmp.CreateOptions = BitmapCreateOptions.IgnoreColorProfile;
                    bmp.EndInit();
                    if (bmp.CanFreeze) bmp.Freeze();
                    Cache[url] = bmp;
                }
                catch
                {
                    // bytes inválidos
                }
            });
        }
        catch
        {
            // rede / 404
        }
        finally
        {
            InFlight.TryRemove(url, out _);
        }
    }

    private static BitmapImage? CreateFromUri(string url, int decodeWidth)
    {
        if (Cache.TryGetValue(url, out var existing))
            return existing;

        var bmp = new BitmapImage();
        bmp.BeginInit();
        bmp.UriSource = new Uri(url, UriKind.Absolute);
        bmp.DecodePixelWidth = decodeWidth;
        bmp.CacheOption = BitmapCacheOption.OnLoad;
        bmp.CreateOptions = BitmapCreateOptions.IgnoreColorProfile;
        bmp.EndInit();
        if (bmp.CanFreeze) bmp.Freeze();
        Cache[url] = bmp;
        return bmp;
    }
}

public sealed class InitialsConverter : IValueConverter
{
    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture)
    {
        var name = (value as string)?.Trim() ?? "";
        var parts = name.Split(' ', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
        if (parts.Length == 0) return "?";
        static char FirstLetter(string s) => char.ToUpperInvariant(s.FirstOrDefault(char.IsLetter));
        if (parts.Length == 1)
        {
            var letters = parts[0].Where(char.IsLetter).Take(2).Select(char.ToUpperInvariant).ToArray();
            return letters.Length == 0 ? "?" : new string(letters);
        }
        var a = FirstLetter(parts[0]);
        var b = FirstLetter(parts[^1]);
        if (a == '\0' && b == '\0') return "?";
        if (b == '\0') return a.ToString();
        if (a == '\0') return b.ToString();
        return $"{a}{b}";
    }

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}

public sealed class HexToBrushConverter : IValueConverter
{
    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture)
    {
        var hex = (value as string)?.Trim();
        if (string.IsNullOrWhiteSpace(hex))
            return BrushFallback("#FFFF4500");
        try
        {
            if (!hex.StartsWith('#')) hex = "#" + hex;
            if (hex.Length == 7) hex = "#FF" + hex[1..];
            var brush = (System.Windows.Media.SolidColorBrush)new System.Windows.Media.BrushConverter().ConvertFrom(hex)!;
            if (brush.CanFreeze) brush.Freeze();
            return brush;
        }
        catch
        {
            return BrushFallback("#FFFF4500");
        }
    }

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        throw new NotSupportedException();

    private static System.Windows.Media.SolidColorBrush BrushFallback(string hex)
    {
        var b = (System.Windows.Media.SolidColorBrush)new System.Windows.Media.BrushConverter().ConvertFrom(hex)!;
        if (b.CanFreeze) b.Freeze();
        return b;
    }
}

public sealed class ActiveLabelConverter : IValueConverter
{
    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        value is true ? "Ativo" : "Inativo";

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}
