using System.Windows;
using CommunityToolkit.Mvvm.ComponentModel;
using GrillFlow.Core.Services;

namespace GrillFlow.App.Views;

/// <summary>Linha editável da conferência de fechamento.</summary>
public sealed partial class CloseRow : ObservableObject
{
    public CloseRow(CaixaClosingLine line) => Line = line;

    public CaixaClosingLine Line { get; }
    public string Method => Line.Method;
    public string ExpectedText => CaixaClosingDraft.Money(Line.Expected);

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(DifferenceText))]
    private string counted = "";

    /// <summary>Diferença contado − esperado, só quando o operador digitou algo válido.</summary>
    public string DifferenceText
    {
        get
        {
            if (!CaixaClosingDraft.TryParseCounted(Counted, out var amount) || amount is null) return "";
            var diff = CaixaClosingDraft.Difference(Line.Expected, amount.Value);
            return diff == 0 ? "" : $"Diferença {CaixaClosingDraft.Money(diff)}";
        }
    }
}

/// <summary>Fechamento de frente de caixa com conferência por forma de pagamento.</summary>
public partial class CloseCaixaWindow : Window
{
    private readonly List<CloseRow> _rows;
    private readonly IReadOnlyList<CaixaClosingLine> _lines;

    public CaixaClosingResult? Result { get; private set; }

    public CloseCaixaWindow(string? operatorName, CaixaClosingPreview preview)
    {
        InitializeComponent();

        _lines = CaixaClosingDraft.BuildLines(preview);
        _rows = _lines.Select(l => new CloseRow(l)).ToList();
        CashRows.ItemsSource = _rows.Where(r => r.Line.IsCash).ToList();
        var others = _rows.Where(r => !r.Line.IsCash).ToList();
        OtherRows.ItemsSource = others;
        OthersExpander.Visibility = others.Count > 0 ? Visibility.Visible : Visibility.Collapsed;

        if (!string.IsNullOrWhiteSpace(operatorName))
            TitleText.Text = $"Fechamento de Frente de Caixa - {operatorName}";

        OpenedText.Text = preview.OpenedAt is { } ms
            ? $"Abertura: {DateTimeOffset.FromUnixTimeMilliseconds(ms).ToLocalTime():dd/MM/yyyy HH:mm}"
            : "";
    }

    private void Save_Click(object sender, RoutedEventArgs e)
    {
        var error = CaixaClosingDraft.Validate(_lines, _rows.Select(r => (string?)r.Counted).ToList(), NotesBox.Text, out var result);
        if (error != null)
        {
            ErrorText.Text = error;
            // valor inválido pode estar escondido no expansor
            OthersExpander.IsExpanded = true;
            return;
        }

        Result = result;
        DialogResult = true;
    }

    private void Cancel_Click(object sender, RoutedEventArgs e) => DialogResult = false;
}
