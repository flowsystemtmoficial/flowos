using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Uma célula do DRE: texto formatado, sinal e tipo da linha (para a cor).</summary>
public sealed record DreCell(string Text, bool IsNegative, string Kind);

/// <summary>Uma linha do DRE (rótulo + um valor por mês + total), já formatada para a tela.</summary>
public sealed record DreViewRow(DreRow Source, IReadOnlyList<DreCell> Cells, DreCell Total, string Arrow)
{
    public string Key => Source.Key;
    public string Label => $"({Source.Sign}) {Source.Label}";
    /// <summary>income | expense | subtotal (cor da linha).</summary>
    public string Kind => Source.Kind;
    public bool IsSubtotal => Source.Kind == "subtotal";
    public bool IsGroup => Source.Group;
    public bool IsChild => Source.Parent is not null;
    /// <summary>Filhos mostram só o nome, sem o "(+)/(-)".</summary>
    public string DisplayLabel => IsChild ? Source.Label : Label;
}

/// <summary>Tela "DRE": demonstrativo mensal (receita, custos, despesas e lucro) em janelas de meses.</summary>
public sealed partial class DreViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly HashSet<string> _expanded = new();
    private DreReport _report = new();
    private bool _loaded;

    public DreViewModel(GrillApiService api)
    {
        _api = api;
        foreach (var n in DreRules.WindowOptions) WindowOptions.Add(n);
        selectedWindow = DreRules.DefaultWindow;
        startMonth = DreRules.DefaultStart(DateTime.Today, DreRules.DefaultWindow);
    }

    public ObservableCollection<int> WindowOptions { get; } = new();
    public ObservableCollection<DreViewRow> Rows { get; } = new();

    /// <summary>Cabeçalhos das colunas de mês (do último relatório carregado).</summary>
    public ObservableCollection<string> MonthHeaders { get; } = new();

    [ObservableProperty] private int selectedWindow;
    [ObservableProperty] private string startMonth;
    [ObservableProperty] private string periodLabel = "";

    public bool IsEmpty => Rows.Count == 0;

    partial void OnSelectedWindowChanged(int value)
    {
        if (_loaded) LoadCommand.Execute(null);
    }

    [RelayCommand]
    private async Task LoadAsync()
    {
        await RunBusyAsync(async () =>
        {
            _report = await _api.GetDreAsync(StartMonth, SelectedWindow);
            _loaded = true;
            Render();
        });
    }

    [RelayCommand]
    private void PreviousPeriod()
    {
        StartMonth = DreRules.Shift(StartMonth, -SelectedWindow);
        LoadCommand.Execute(null);
    }

    [RelayCommand]
    private void NextPeriod()
    {
        StartMonth = DreRules.Shift(StartMonth, SelectedWindow);
        LoadCommand.Execute(null);
    }

    [RelayCommand]
    private void ToggleGroup(DreViewRow? row)
    {
        if (row is not { IsGroup: true }) return;
        if (!_expanded.Remove(row.Key)) _expanded.Add(row.Key);
        Render();
    }

    private void Render()
    {
        MonthHeaders.Clear();
        foreach (var m in _report.Months) MonthHeaders.Add(DreRules.MonthHeader(m));
        PeriodLabel = DreRules.PeriodLabel(_report.Months);

        Rows.Clear();
        foreach (var r in CashFlowRules.Visible(_report.Rows.Select(ToCashFlowRow), _expanded))
        {
            var source = _report.Rows.First(x => x.Key == r.Key);
            var arrow = source.Group ? (_expanded.Contains(source.Key) ? "▾" : "▸") : "";
            DreCell Make(decimal v) => new(CashFlowRules.Cell(v), v < 0, source.Kind);
            Rows.Add(new DreViewRow(source, source.Values.Select(Make).ToList(), Make(source.Total), arrow));
        }
        OnPropertyChanged(nameof(IsEmpty));
    }

    // Reaproveita a regra de visibilidade (filho some quando o pai está recolhido) do Fluxo de caixa.
    private static CashFlowRow ToCashFlowRow(DreRow r) => new() { Key = r.Key, Parent = r.Parent };
}
