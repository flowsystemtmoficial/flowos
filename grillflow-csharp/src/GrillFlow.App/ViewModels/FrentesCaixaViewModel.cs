using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Frentes de caixa: turnos abertos e fechados no período, com vendas e saldo.</summary>
public sealed partial class FrentesCaixaViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public FrentesCaixaViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
        var pt = new CultureInfo("pt-BR");
        var today = DateTime.Today;
        fromText = today.AddDays(-6).ToString("dd/MM/yyyy", pt);
        toText = today.ToString("dd/MM/yyyy", pt);
    }

    public ObservableCollection<CaixaShift> Shifts { get; } = new();
    public IReadOnlyList<string> StatusOptions { get; } = ["Todos", "Abertos", "Fechados"];

    [ObservableProperty] private string fromText;
    [ObservableProperty] private string toText;
    [ObservableProperty] private string selectedStatus = "Todos";
    [ObservableProperty] private string summaryText = "";

    public bool IsEmpty => Shifts.Count == 0;

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(SearchCoreAsync);

    [RelayCommand]
    private async Task SearchAsync() => await RunBusyAsync(SearchCoreAsync);

    [RelayCommand]
    private async Task DeleteAsync(CaixaShift? shift)
    {
        if (shift is null || !shift.CanDelete) return;
        if (!_dialogs.Confirm(
                $"Apagar o turno de {shift.OpenedText} a {shift.ClosedText}?\n\n"
                + $"As vendas dele ({shift.SalesText}) e os movimentos saem dos relatórios. "
                + "Use só para turnos de teste.",
                "Apagar turno de teste")) return;
        await RunBusyAsync(async () =>
        {
            await _api.DeleteCaixaShiftAsync(shift.Id);
            await SearchCoreAsync();
        });
    }

    private async Task SearchCoreAsync()
    {
        if (DriverSettlementRules.ValidateRange(FromText, ToText, out var from, out var to) is { } error)
        {
            ErrorMessage = error;
            return;
        }
        var list = await _api.GetCaixaShiftsAsync(from, to);
        IEnumerable<CaixaShift> source = SelectedStatus switch
        {
            "Abertos" => list.Where(s => s.IsOpen),
            "Fechados" => list.Where(s => !s.IsOpen),
            _ => list,
        };
        var filtered = source.ToList();
        Shifts.Clear();
        foreach (var s in filtered) Shifts.Add(s);
        SummaryText = $"{filtered.Count} turno(s) · vendas: {DriverSettlementRules.Money(filtered.Sum(s => s.SalesTotal))}";
        OnPropertyChanged(nameof(IsEmpty));
    }
}
