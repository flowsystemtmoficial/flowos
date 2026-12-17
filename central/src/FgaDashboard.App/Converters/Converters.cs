using System.Globalization;
using System.Windows;
using System.Windows.Data;
using System.Windows.Media;
using FgaDashboard.App.Models;

namespace FgaDashboard.App.Converters;

public sealed class BoolToVisibilityConverter : IValueConverter
{
    public bool Invert { get; set; }

    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture)
    {
        var b = value is bool v && v;
        if (Invert) b = !b;
        return b ? Visibility.Visible : Visibility.Collapsed;
    }

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture)
        => throw new NotSupportedException();
}

public sealed class NullToVisibilityConverter : IValueConverter
{
    public bool Invert { get; set; }

    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture)
    {
        var isNull = value is null;
        if (Invert) isNull = !isNull;
        return isNull ? Visibility.Collapsed : Visibility.Visible;
    }

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture)
        => throw new NotSupportedException();
}

public sealed class StatusDotBrushConverter : IValueConverter
{
    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture)
    {
        var status = value as string ?? "";
        return status switch
        {
            "running" => System.Windows.Application.Current.Resources["WarnBrush"],
            "ok" => System.Windows.Application.Current.Resources["Accent2Brush"],
            "fail" => System.Windows.Application.Current.Resources["DangerBrush"],
            "killed" or "interrompido" => new SolidColorBrush(Color.FromRgb(0x6b, 0x72, 0x80)),
            _ => System.Windows.Application.Current.Resources["MutedBrush"],
        };
    }

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture)
        => throw new NotSupportedException();
}

public sealed class JobStatusDotBrushConverter : IValueConverter
{
    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture)
    {
        var status = value is JobStatus s ? s : JobStatus.Ok;
        return status switch
        {
            JobStatus.Running => System.Windows.Application.Current.Resources["WarnBrush"],
            JobStatus.Ok => System.Windows.Application.Current.Resources["Accent2Brush"],
            JobStatus.Fail => System.Windows.Application.Current.Resources["DangerBrush"],
            _ => new SolidColorBrush(Color.FromRgb(0x6b, 0x72, 0x80)),
        };
    }

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture)
        => throw new NotSupportedException();
}
