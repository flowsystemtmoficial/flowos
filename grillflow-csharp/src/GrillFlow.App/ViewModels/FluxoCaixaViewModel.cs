using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Uma célula do quadro: texto já formatado e sinal para a cor.</summary>
public sealed record CashFlowCell(string Text, bool IsNegative, bool IsZero, bool IsCurrentMonth);

/// <summary>Uma linha do quadro (rótulo + 12 meses + total do ano), já formatada para a tela.</summary>
public sealed record FluxoCaixaRow(CashFlowRow Source, IReadOnlyList<CashFlowCell> Cells, CashFlowCell Total, string Arrow)
{
    public string Key => Source.Key;
    public string Label => Source.Label;
    public string Section => Source.Section;
    public string Kind => Source.Kind;
    public bool IsGroup => Source.Group;
    public bool IsChild => Source.Parent is not null;
    /// <summary>Primeira linha de cada seção mostra o nome dela na faixa lateral.</summary>
    public string SectionTitle { get; init; } = "";
}

/// <summary>Tela "Fluxo de caixa": quadro mensal do ano com saldo, receitas e despesas.</summary>
public sealed partial class FluxoCaixaViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly HashSet<string> _expanded = new();
    private CashFlowReport _report = new();
    private bool _loaded;

    public FluxoCaixaViewModel(GrillApiService api)
    {
        _api = api;
        year = DateTime.Today.Year;
        foreach (var (value, label) in CashFlowRules.Accounts) AccountOptions.Add(new FilterOption(value, label));
        selectedAccount = AccountOptions[0];
    }

    public IReadOnlyList<string> MonthHeaders => CashFlowRules.MonthHeaders;
    public int CurrentMonthIndex => CashFlowRules.CurrentMonthIndex(Year, DateTime.Today);

    public ObservableCollection<FilterOption> AccountOptions { get; } = new();
    public ObservableCollection<FluxoCaixaRow> Rows { get; } = new();

    [ObservableProperty] private int year;
    [ObservableProperty] private FilterOption selectedAccount;
    [ObservableProperty] private bool showForecast;

    public bool IsEmpty => Rows.Count == 0;

    partial void OnSelectedAccountChanged(FilterOption value) => Reload();
    partial void OnShowForecastChanged(bool value) => Reload();

    private void Reload()
    {
        if (_loaded) LoadCommand.Execute(null);
    }

    [RelayCommand]
    private async Task LoadAsync()
    {
        await RunBusyAsync(async () =>
        {
            _report = await _api.GetCashFlowAsync(Year, SelectedAccount?.Value ?? "todas", ShowForecast);
            _loaded = true;
            OnPropertyChanged(nameof(CurrentMonthIndex));
            Render();
        });
    }

    [RelayCommand]
    private void PreviousYear()
    {
        Year--;
        LoadCommand.Execute(null);
    }

    [RelayCommand]
    private void NextYear()
    {
        Year++;
        LoadCommand.Execute(null);
    }

    [RelayCommand]
    private void ToggleGroup(FluxoCaixaRow? row)
    {
        if (row is not { IsGroup: true }) return;
        if (!_expanded.Remove(row.Key)) _expanded.Add(row.Key);
        Render();
    }

    private void Render()
    {
        var current = CurrentMonthIndex;
        CashFlowCell Make(decimal v, bool isCurrent = false) =>
            new(CashFlowRules.Cell(v), v < 0, v == 0, isCurrent);

        Rows.Clear();
        string? lastSection = null;
        foreach (var r in CashFlowRules.Visible(_report.Rows, _expanded))
        {
            var cells = r.Values.Select((v, i) => Make(v, i == current)).ToList();
            var arrow = r.Group ? (_expanded.Contains(r.Key) ? "▾" : "▸") : "";
            Rows.Add(new FluxoCaixaRow(r, cells, Make(r.Total), arrow)
            {
                SectionTitle = r.Section != lastSection ? SectionName(r.Section) : "",
            });
            lastSection = r.Section;
        }
        OnPropertyChanged(nameof(IsEmpty));
    }

    private static string SectionName(string section) => section switch
    {
        "saldo" => "SALDO",
        "receitas" => "RECEITAS",
        "despesas" => "DESPESAS",
        _ => "RESULTADO",
    };
}
