using System.Globalization;
using System.Linq;
using System.Windows;
using System.Windows.Media;
using System.Windows.Threading;

namespace GrillFlow.App.Controls;

public sealed class HourlyAreaChart : FrameworkElement
{
    public static readonly DependencyProperty ValuesProperty = DependencyProperty.Register(
        nameof(Values), typeof(IList<double>), typeof(HourlyAreaChart),
        new FrameworkPropertyMetadata(null, FrameworkPropertyMetadataOptions.AffectsRender, OnDataChanged));

    public static readonly DependencyProperty RevealProperty = DependencyProperty.Register(
        nameof(Reveal), typeof(double), typeof(HourlyAreaChart),
        new FrameworkPropertyMetadata(1.0, FrameworkPropertyMetadataOptions.AffectsRender));

    public IList<double>? Values
    {
        get => (IList<double>?)GetValue(ValuesProperty);
        set => SetValue(ValuesProperty, value);
    }

    public double Reveal
    {
        get => (double)GetValue(RevealProperty);
        set => SetValue(RevealProperty, value);
    }

    private static void OnDataChanged(DependencyObject d, DependencyPropertyChangedEventArgs e)
    {
        if (d is HourlyAreaChart chart) chart.PlayReveal();
    }

    private void PlayReveal()
    {
        Reveal = 0;
        var clock = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(16) };
        var start = DateTime.UtcNow;
        const double durationMs = 900;
        clock.Tick += (_, _) =>
        {
            var t = (DateTime.UtcNow - start).TotalMilliseconds / durationMs;
            if (t >= 1)
            {
                Reveal = 1;
                clock.Stop();
                return;
            }
            // ease-out cubic
            Reveal = 1 - Math.Pow(1 - t, 3);
        };
        clock.Start();
    }

    protected override void OnRender(DrawingContext dc)
    {
        var w = ActualWidth;
        var h = ActualHeight;
        if (w < 8 || h < 8) return;

        var values = Values;
        if (values == null || values.Count == 0)
        {
            DrawEmpty(dc, w, h);
            return;
        }

        var startHour = 10;
        var endHour = Math.Min(23, values.Count - 1);
        var count = endHour - startHour + 1;
        if (count < 2)
        {
            DrawEmpty(dc, w, h);
            return;
        }

        var slice = new double[count];
        var max = 0.0;
        for (var i = 0; i < count; i++)
        {
            var v = i + startHour < values.Count ? Math.Max(0, values[i + startHour]) : 0;
            slice[i] = v;
            if (v > max) max = v;
        }
        if (max <= 0) max = 1;

        var padL = 36.0;
        var padR = 12.0;
        var padT = 16.0;
        var padB = 28.0;
        var plotW = w - padL - padR;
        var plotH = h - padT - padB;

        var gridPen = new Pen(new SolidColorBrush(Color.FromArgb(28, 255, 255, 255)), 1);
        for (var g = 0; g <= 3; g++)
        {
            var y = padT + plotH * g / 3.0;
            dc.DrawLine(gridPen, new Point(padL, y), new Point(padL + plotW, y));
        }

        var typeface = new Typeface(new FontFamily("Segoe UI"), FontStyles.Normal, FontWeights.SemiBold, FontStretches.Normal);
        for (var g = 0; g <= 3; g++)
        {
            var val = max * (3 - g) / 3.0;
            var label = val >= 1000 ? $"{val / 1000:0.#}k" : $"{val:0}";
            var ft = new FormattedText(label, CultureInfo.GetCultureInfo("pt-BR"), FlowDirection.LeftToRight,
                typeface, 10, new SolidColorBrush(Color.FromArgb(140, 255, 255, 255)), VisualTreeHelper.GetDpi(this).PixelsPerDip);
            dc.DrawText(ft, new Point(2, padT + plotH * g / 3.0 - ft.Height / 2));
        }

        var points = new Point[count];
        for (var i = 0; i < count; i++)
        {
            var x = padL + plotW * i / (count - 1.0);
            var y = padT + plotH * (1 - slice[i] / max);
            points[i] = new Point(x, y);
        }

        var revealX = padL + plotW * Math.Clamp(Reveal, 0, 1);
        dc.PushClip(new RectangleGeometry(new Rect(0, 0, revealX + 2, h)));

        var area = new StreamGeometry();
        using (var ctx = area.Open())
        {
            ctx.BeginFigure(new Point(points[0].X, padT + plotH), true, true);
            ctx.LineTo(points[0], true, false);
            for (var i = 1; i < points.Length; i++)
                ctx.BezierTo(Mid(points[i - 1], points[i]), Mid(points[i - 1], points[i]), points[i], true, false);
            ctx.LineTo(new Point(points[^1].X, padT + plotH), true, false);
        }
        area.Freeze();

        var fill = new LinearGradientBrush(
            Color.FromArgb(160, 255, 69, 0),
            Color.FromArgb(10, 255, 179, 0),
            new Point(0.5, 0), new Point(0.5, 1));
        dc.DrawGeometry(fill, null, area);

        var line = new StreamGeometry();
        using (var ctx = line.Open())
        {
            ctx.BeginFigure(points[0], false, false);
            for (var i = 1; i < points.Length; i++)
                ctx.BezierTo(Mid(points[i - 1], points[i]), Mid(points[i - 1], points[i]), points[i], true, false);
        }
        line.Freeze();

        var stroke = new Pen(new LinearGradientBrush(
            Color.FromRgb(255, 179, 0), Color.FromRgb(255, 69, 0), 0), 3.2)
        {
            StartLineCap = PenLineCap.Round,
            EndLineCap = PenLineCap.Round,
            LineJoin = PenLineJoin.Round,
        };
        dc.DrawGeometry(null, stroke, line);

        // peak glow
        var peakIdx = 0;
        for (var i = 1; i < slice.Length; i++)
            if (slice[i] > slice[peakIdx]) peakIdx = i;
        if (slice[peakIdx] > 0)
        {
            var p = points[peakIdx];
            dc.DrawEllipse(new SolidColorBrush(Color.FromArgb(60, 255, 179, 0)), null, p, 14, 14);
            dc.DrawEllipse(new SolidColorBrush(Color.FromRgb(255, 179, 0)),
                new Pen(Brushes.White, 1.5), p, 5, 5);
        }

        dc.Pop();

        int[] labelHours = [11, 13, 15, 18, 20, 22];
        foreach (var hour in labelHours)
        {
            if (hour < startHour || hour > endHour) continue;
            var i = hour - startHour;
            var x = padL + plotW * i / (count - 1.0);
            var ft = new FormattedText($"{hour}h", CultureInfo.GetCultureInfo("pt-BR"), FlowDirection.LeftToRight,
                typeface, 11, new SolidColorBrush(Color.FromArgb(150, 255, 255, 255)), VisualTreeHelper.GetDpi(this).PixelsPerDip);
            dc.DrawText(ft, new Point(x - ft.Width / 2, h - padB + 6));
        }
    }

    private static Point Mid(Point a, Point b) => new((a.X + b.X) / 2, (a.Y + b.Y) / 2);

    private void DrawEmpty(DrawingContext dc, double w, double h)
    {
        var ft = new FormattedText("Sem vendas no período", CultureInfo.GetCultureInfo("pt-BR"),
            FlowDirection.LeftToRight,
            new Typeface("Segoe UI"), 13,
            new SolidColorBrush(Color.FromArgb(120, 255, 255, 255)),
            VisualTreeHelper.GetDpi(this).PixelsPerDip);
        dc.DrawText(ft, new Point((w - ft.Width) / 2, (h - ft.Height) / 2));
    }
}

public sealed class CategoryDonutChart : FrameworkElement
{
    public static readonly DependencyProperty CarnesProperty = DependencyProperty.Register(
        nameof(Carnes), typeof(double), typeof(CategoryDonutChart),
        new FrameworkPropertyMetadata(0.0, FrameworkPropertyMetadataOptions.AffectsRender, OnDataChanged));

    public static readonly DependencyProperty BebidasProperty = DependencyProperty.Register(
        nameof(Bebidas), typeof(double), typeof(CategoryDonutChart),
        new FrameworkPropertyMetadata(0.0, FrameworkPropertyMetadataOptions.AffectsRender, OnDataChanged));

    public static readonly DependencyProperty ExtrasProperty = DependencyProperty.Register(
        nameof(Extras), typeof(double), typeof(CategoryDonutChart),
        new FrameworkPropertyMetadata(0.0, FrameworkPropertyMetadataOptions.AffectsRender, OnDataChanged));

    public static readonly DependencyProperty RevealProperty = DependencyProperty.Register(
        nameof(Reveal), typeof(double), typeof(CategoryDonutChart),
        new FrameworkPropertyMetadata(1.0, FrameworkPropertyMetadataOptions.AffectsRender));

    public double Carnes
    {
        get => (double)GetValue(CarnesProperty);
        set => SetValue(CarnesProperty, value);
    }

    public double Bebidas
    {
        get => (double)GetValue(BebidasProperty);
        set => SetValue(BebidasProperty, value);
    }

    public double Extras
    {
        get => (double)GetValue(ExtrasProperty);
        set => SetValue(ExtrasProperty, value);
    }

    public double Reveal
    {
        get => (double)GetValue(RevealProperty);
        set => SetValue(RevealProperty, value);
    }

    private static void OnDataChanged(DependencyObject d, DependencyPropertyChangedEventArgs e)
    {
        if (d is CategoryDonutChart chart) chart.PlayReveal();
    }

    private void PlayReveal()
    {
        Reveal = 0;
        var clock = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(16) };
        var start = DateTime.UtcNow;
        const double durationMs = 1100;
        clock.Tick += (_, _) =>
        {
            var t = (DateTime.UtcNow - start).TotalMilliseconds / durationMs;
            if (t >= 1)
            {
                Reveal = 1;
                clock.Stop();
                return;
            }
            Reveal = 1 - Math.Pow(1 - t, 3);
        };
        clock.Start();
    }

    protected override void OnRender(DrawingContext dc)
    {
        var size = Math.Min(ActualWidth, ActualHeight);
        if (size < 20) return;

        var cx = ActualWidth / 2;
        var cy = ActualHeight / 2;
        var outer = size * 0.42;
        var inner = outer * 0.58;
        var total = Carnes + Bebidas + Extras;

        // track ring
        dc.DrawEllipse(null, new Pen(new SolidColorBrush(Color.FromArgb(40, 255, 255, 255)), outer - inner),
            new Point(cx, cy), (outer + inner) / 2, (outer + inner) / 2);

        if (total <= 0)
        {
            var ft = new FormattedText("—", CultureInfo.GetCultureInfo("pt-BR"), FlowDirection.LeftToRight,
                new Typeface(new FontFamily("Segoe UI"), FontStyles.Normal, FontWeights.Bold, FontStretches.Normal),
                22, new SolidColorBrush(Color.FromArgb(100, 255, 255, 255)), VisualTreeHelper.GetDpi(this).PixelsPerDip);
            dc.DrawText(ft, new Point(cx - ft.Width / 2, cy - ft.Height / 2));
            return;
        }

        var segments = new (double Value, Color Color)[]
        {
            (Carnes, Color.FromRgb(255, 69, 0)),
            (Bebidas, Color.FromRgb(255, 179, 0)),
            (Extras, Color.FromArgb(180, 200, 200, 210)),
        };

        var angle = -90.0;
        var reveal = Math.Clamp(Reveal, 0, 1);
        foreach (var (value, color) in segments)
        {
            if (value <= 0) continue;
            var sweep = 360.0 * (value / total) * reveal;
            DrawArc(dc, cx, cy, outer, inner, angle, sweep, color);
            angle += 360.0 * (value / total);
        }

        var dominant = Math.Max(Carnes, Math.Max(Bebidas, Extras));
        var pct = total > 0 ? dominant / total * 100 : 0;
        var center = new FormattedText($"{pct:0}%", CultureInfo.GetCultureInfo("pt-BR"),
            FlowDirection.LeftToRight,
            new Typeface(new FontFamily("Segoe UI"), FontStyles.Normal, FontWeights.Bold, FontStretches.Normal),
            20, Brushes.White, VisualTreeHelper.GetDpi(this).PixelsPerDip);
        dc.DrawText(center, new Point(cx - center.Width / 2, cy - center.Height / 2 - 6));

        var sub = new FormattedText("líder", CultureInfo.GetCultureInfo("pt-BR"), FlowDirection.LeftToRight,
            new Typeface("Segoe UI"), 11,
            new SolidColorBrush(Color.FromArgb(140, 255, 255, 255)), VisualTreeHelper.GetDpi(this).PixelsPerDip);
        dc.DrawText(sub, new Point(cx - sub.Width / 2, cy + 10));
    }

    private static void DrawArc(DrawingContext dc, double cx, double cy, double outer, double inner,
        double startDeg, double sweepDeg, Color color)
    {
        if (sweepDeg <= 0.1) return;
        var startRad = startDeg * Math.PI / 180;
        var endRad = (startDeg + sweepDeg) * Math.PI / 180;
        var large = sweepDeg > 180;

        var o1 = new Point(cx + Math.Cos(startRad) * outer, cy + Math.Sin(startRad) * outer);
        var o2 = new Point(cx + Math.Cos(endRad) * outer, cy + Math.Sin(endRad) * outer);
        var i1 = new Point(cx + Math.Cos(endRad) * inner, cy + Math.Sin(endRad) * inner);
        var i2 = new Point(cx + Math.Cos(startRad) * inner, cy + Math.Sin(startRad) * inner);

        var geo = new StreamGeometry();
        using (var ctx = geo.Open())
        {
            ctx.BeginFigure(o1, true, true);
            ctx.ArcTo(o2, new Size(outer, outer), 0, large, SweepDirection.Clockwise, true, false);
            ctx.LineTo(i1, true, false);
            ctx.ArcTo(i2, new Size(inner, inner), 0, large, SweepDirection.Counterclockwise, true, false);
        }
        geo.Freeze();
        dc.DrawGeometry(new SolidColorBrush(color), null, geo);
    }
}

public sealed class PeakBarsChart : FrameworkElement
{
    public static readonly DependencyProperty ValuesProperty = DependencyProperty.Register(
        nameof(Values), typeof(IList<double>), typeof(PeakBarsChart),
        new FrameworkPropertyMetadata(null, FrameworkPropertyMetadataOptions.AffectsRender, OnDataChanged));

    public static readonly DependencyProperty RevealProperty = DependencyProperty.Register(
        nameof(Reveal), typeof(double), typeof(PeakBarsChart),
        new FrameworkPropertyMetadata(1.0, FrameworkPropertyMetadataOptions.AffectsRender));

    public IList<double>? Values
    {
        get => (IList<double>?)GetValue(ValuesProperty);
        set => SetValue(ValuesProperty, value);
    }

    public double Reveal
    {
        get => (double)GetValue(RevealProperty);
        set => SetValue(RevealProperty, value);
    }

    private static void OnDataChanged(DependencyObject d, DependencyPropertyChangedEventArgs e)
    {
        if (d is PeakBarsChart chart) chart.PlayReveal();
    }

    private void PlayReveal()
    {
        Reveal = 0;
        var clock = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(16) };
        var start = DateTime.UtcNow;
        const double durationMs = 850;
        clock.Tick += (_, _) =>
        {
            var t = (DateTime.UtcNow - start).TotalMilliseconds / durationMs;
            if (t >= 1)
            {
                Reveal = 1;
                clock.Stop();
                return;
            }
            Reveal = 1 - Math.Pow(1 - t, 3);
        };
        clock.Start();
    }

    protected override void OnRender(DrawingContext dc)
    {
        var w = ActualWidth;
        var h = ActualHeight;
        if (w < 8 || h < 8) return;

        var values = Values;
        if (values == null || values.Count == 0) return;

        var hours = new[] { 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22 };
        var slice = new double[hours.Length];
        var max = 0.0;
        for (var i = 0; i < hours.Length; i++)
        {
            var hour = hours[i];
            var v = hour < values.Count ? Math.Max(0, values[hour]) : 0;
            slice[i] = v;
            if (v > max) max = v;
        }
        if (max <= 0) max = 1;

        var padB = 22.0;
        var padT = 8.0;
        var gap = 6.0;
        var barW = (w - gap * (hours.Length - 1)) / hours.Length;
        var plotH = h - padB - padT;
        var reveal = Math.Clamp(Reveal, 0, 1);
        var peak = slice.Max();
        var typeface = new Typeface("Segoe UI");

        for (var i = 0; i < hours.Length; i++)
        {
            var ratio = slice[i] / max * reveal;
            var barH = Math.Max(2, plotH * ratio);
            var x = i * (barW + gap);
            var y = padT + plotH - barH;
            var isPeak = slice[i] >= peak && slice[i] > 0;
            var brush = isPeak
                ? new LinearGradientBrush(Color.FromRgb(255, 179, 0), Color.FromRgb(255, 69, 0), 90)
                : new LinearGradientBrush(Color.FromArgb(200, 255, 90, 20), Color.FromArgb(80, 255, 69, 0), 90);

            var rect = new Rect(x, y, barW, barH);
            dc.DrawRoundedRectangle(brush, null, rect, 4, 4);

            if (isPeak && reveal > 0.85)
            {
                dc.DrawRoundedRectangle(null, new Pen(new SolidColorBrush(Color.FromArgb(180, 255, 179, 0)), 1.2),
                    rect, 4, 4);
            }

            var label = new FormattedText($"{hours[i]}", CultureInfo.GetCultureInfo("pt-BR"), FlowDirection.LeftToRight,
                typeface, 10,
                new SolidColorBrush(Color.FromArgb((byte)(isPeak ? 220 : 120), 255, 255, 255)),
                VisualTreeHelper.GetDpi(this).PixelsPerDip);
            dc.DrawText(label, new Point(x + (barW - label.Width) / 2, h - padB + 4));
        }
    }
}

/// <summary>Heatmap semanal: linhas = horas, colunas = dias (Seg→Dom).</summary>
public sealed class WeekHeatmapChart : FrameworkElement
{
    public static readonly DependencyProperty CellsProperty = DependencyProperty.Register(
        nameof(Cells), typeof(IList<HeatmapPoint>), typeof(WeekHeatmapChart),
        new FrameworkPropertyMetadata(null, FrameworkPropertyMetadataOptions.AffectsRender, OnDataChanged));

    public static readonly DependencyProperty RevealProperty = DependencyProperty.Register(
        nameof(Reveal), typeof(double), typeof(WeekHeatmapChart),
        new FrameworkPropertyMetadata(1.0, FrameworkPropertyMetadataOptions.AffectsRender));

    public IList<HeatmapPoint>? Cells
    {
        get => (IList<HeatmapPoint>?)GetValue(CellsProperty);
        set => SetValue(CellsProperty, value);
    }

    public double Reveal
    {
        get => (double)GetValue(RevealProperty);
        set => SetValue(RevealProperty, value);
    }

    private static readonly int[] DisplayHours = [11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22];
    // Postgres DOW: 0=Dom … 6=Sáb → exibir Seg→Dom
    private static readonly int[] DowOrder = [1, 2, 3, 4, 5, 6, 0];
    private static readonly string[] DowLabels = ["Seg", "Ter", "Qua", "Qui", "Sex", "Sáb", "Dom"];

    private static void OnDataChanged(DependencyObject d, DependencyPropertyChangedEventArgs e)
    {
        if (d is WeekHeatmapChart chart) chart.PlayReveal();
    }

    private void PlayReveal()
    {
        Reveal = 0;
        var clock = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(16) };
        var start = DateTime.UtcNow;
        const double durationMs = 900;
        clock.Tick += (_, _) =>
        {
            var t = (DateTime.UtcNow - start).TotalMilliseconds / durationMs;
            if (t >= 1)
            {
                Reveal = 1;
                clock.Stop();
                return;
            }
            Reveal = 1 - Math.Pow(1 - t, 3);
        };
        clock.Start();
    }

    protected override void OnRender(DrawingContext dc)
    {
        var w = ActualWidth;
        var h = ActualHeight;
        if (w < 40 || h < 40) return;

        var padL = 34.0;
        var padT = 4.0;
        var padB = 22.0;
        var padR = 4.0;
        var cols = DowOrder.Length;
        var rows = DisplayHours.Length;
        var cellW = (w - padL - padR) / cols;
        var cellH = (h - padT - padB) / rows;
        var gap = 2.0;
        var reveal = Math.Clamp(Reveal, 0, 1);
        var dpi = VisualTreeHelper.GetDpi(this).PixelsPerDip;
        var typeface = new Typeface("Segoe UI");

        var lookup = new Dictionary<(int Dow, int Hour), double>();
        var max = 0.0;
        if (Cells != null)
        {
            foreach (var c in Cells)
            {
                lookup[(c.Dow, c.Hour)] = c.Intensity;
                if (c.RawTotal > max) max = c.RawTotal;
            }
        }

        for (var r = 0; r < rows; r++)
        {
            var hour = DisplayHours[r];
            var y = padT + r * cellH;
            var hourLabel = new FormattedText($"{hour}h", CultureInfo.GetCultureInfo("pt-BR"),
                FlowDirection.LeftToRight, typeface, 9,
                new SolidColorBrush(Color.FromArgb(140, 255, 255, 255)), dpi);
            dc.DrawText(hourLabel, new Point(2, y + (cellH - hourLabel.Height) / 2));

            for (var c = 0; c < cols; c++)
            {
                var dow = DowOrder[c];
                lookup.TryGetValue((dow, hour), out var intensity);
                var alpha = (byte)Math.Clamp((int)(18 + intensity * 220 * reveal), 18, 255);
                var color = intensity <= 0
                    ? Color.FromArgb(28, 255, 255, 255)
                    : Color.FromArgb(alpha, 255, (byte)(40 + 80 * (1 - intensity)), 0);

                var rect = new Rect(
                    padL + c * cellW + gap / 2,
                    y + gap / 2,
                    Math.Max(2, cellW - gap),
                    Math.Max(2, cellH - gap));
                dc.DrawRoundedRectangle(new SolidColorBrush(color), null, rect, 3, 3);
            }
        }

        for (var c = 0; c < cols; c++)
        {
            var ft = new FormattedText(DowLabels[c], CultureInfo.GetCultureInfo("pt-BR"),
                FlowDirection.LeftToRight, typeface, 10,
                new SolidColorBrush(Color.FromArgb(160, 255, 255, 255)), dpi);
            var x = padL + c * cellW + (cellW - ft.Width) / 2;
            dc.DrawText(ft, new Point(x, h - padB + 4));
        }
    }
}

public sealed class HeatmapPoint
{
    public int Dow { get; init; }
    public int Hour { get; init; }
    public double Intensity { get; init; }
    public double RawTotal { get; init; }
}
