using System.Text.RegularExpressions;
using System.Windows.Documents;
using System.Windows.Media;

namespace FgaDashboard.App.Services;

/// <summary>Estado de cor/negrito carregado entre chunks (códigos ANSI podem atravessar a borda do chunk).</summary>
public sealed class AnsiRunState
{
    public Brush? Foreground;
    public bool Bold;
}

/// <summary>
/// Porta simplificada de ansiToHtml/collapseCR em dashboard/public/index.html:269-309: converte
/// texto com códigos SGR (cores ANSI) em Runs de um FlowDocument. Diferença deliberada: não
/// recria barras de progresso que usam \r pra sobrescrever a mesma linha (o JS re-renderiza o
/// buffer inteiro a cada chunk; aqui appendamos incrementalmente por custo/benefício) — \r solto
/// vira apenas quebra de linha, então build com progress bar fica mais verboso, não quebrado.
/// </summary>
public static partial class AnsiTextConverter
{
    [GeneratedRegex(@"\x1b\[([0-9;]*)m")]
    private static partial Regex SgrRegex();

    private static readonly Dictionary<int, Brush> Foregrounds = new()
    {
        [30] = Brush("#5C6370"),
        [31] = Brush("#F87171"),
        [32] = Brush("#34D399"),
        [33] = Brush("#FBBF24"),
        [34] = Brush("#60A5FA"),
        [35] = Brush("#C084FC"),
        [36] = Brush("#22D3EE"),
        [37] = Brush("#E6E8EE"),
    };

    private static SolidColorBrush Brush(string hex)
    {
        var b = new SolidColorBrush((Color)ColorConverter.ConvertFromString(hex)!);
        b.Freeze();
        return b;
    }

    public static void AppendChunk(Paragraph target, string rawChunk, AnsiRunState state)
    {
        var text = rawChunk.Replace("\r\n", "\n").Replace('\r', '\n');

        var lastIndex = 0;
        foreach (Match m in SgrRegex().Matches(text))
        {
            if (m.Index > lastIndex)
            {
                AddRun(target, text[lastIndex..m.Index], state);
            }
            lastIndex = m.Index + m.Length;

            var codes = m.Groups[1].Value == ""
                ? [0]
                : m.Groups[1].Value.Split(';').Select(s => int.TryParse(s, out var n) ? n : 0).ToArray();

            foreach (var code in codes)
            {
                switch (code)
                {
                    case 0:
                        state.Foreground = null;
                        state.Bold = false;
                        break;
                    case 1:
                        state.Bold = true;
                        break;
                    default:
                        if (Foregrounds.TryGetValue(code, out var brush)) state.Foreground = brush;
                        break;
                }
            }
        }

        if (lastIndex < text.Length)
        {
            AddRun(target, text[lastIndex..], state);
        }
    }

    private static void AddRun(Paragraph target, string text, AnsiRunState state)
    {
        if (text.Length == 0) return;
        var run = new Run(text);
        if (state.Foreground is not null) run.Foreground = state.Foreground;
        if (state.Bold) run.FontWeight = System.Windows.FontWeights.SemiBold;
        target.Inlines.Add(run);
    }
}
