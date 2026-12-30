using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Diária de um dia; o valor é editável enquanto não foi acertada.</summary>
public sealed partial class DriverDailyRowViewModel : ObservableObject
{
    private readonly Func<DriverDailyRowViewModel, Task>? _save;

    public DriverDailyRowViewModel(DriverDailyEntry entry, Func<DriverDailyRowViewModel, Task> save)
    {
        Day = entry.Day;
        DayText = DriverSettlementRules.DayToBr(entry.Day);
        Paid = entry.Paid;
        amountText = entry.Amount.ToString("0.00", CultureInfo.GetCultureInfo("pt-BR"));
        Amount = entry.Amount;
        _save = save;
    }

    public string Day { get; }
    public string DayText { get; }
    public bool Paid { get; }
    public bool CanEdit => !Paid;
    public decimal Amount { get; set; }

    [ObservableProperty]
    private string amountText;

    partial void OnAmountTextChanged(string value) => _ = _save?.Invoke(this);
}

public sealed partial class DriverDeliveryRowViewModel : ObservableObject
{
    private readonly Func<DriverDeliveryRowViewModel, Task>? _save;

    public DriverDeliveryRowViewModel(DriverDeliveryEntry entry, Func<DriverDeliveryRowViewModel, Task> save)
    {
        Id = entry.Id;
        NumberText = entry.Number?.ToString(CultureInfo.InvariantCulture) ?? "—";
        DayText = DriverSettlementRules.DayToBr(entry.Day);
        Neighborhood = entry.Neighborhood;
        Paid = entry.Paid;
        Commission = entry.Commission;
        commissionText = entry.Commission.ToString("0.00", CultureInfo.GetCultureInfo("pt-BR"));
        _save = save;
    }

    public string Id { get; }
    public string NumberText { get; }
    public string DayText { get; }
    public string Neighborhood { get; }
    public bool Paid { get; }
    public bool CanEdit => !Paid;
    public string StatusText => DriverSettlementRules.StatusLabel(Paid);
    public decimal Commission { get; set; }

    [ObservableProperty]
    private string commissionText;

    partial void OnCommissionTextChanged(string value) => _ = _save?.Invoke(this);
}

/// <summary>Detalhes do acerto de um entregador: diárias, entregas, comissões e o pagamento.</summary>
public sealed partial class DriverDetailsViewModel : ViewModelBase
{
    private static readonly CultureInfo PtBr = new("pt-BR");

    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private readonly PrintService _print;
    private readonly string _driver;
    private readonly string _fromIso;
    private readonly string _toIso;
    private string? _driverId;
    private bool _loading;

    public DriverDetailsViewModel(
        GrillApiService api, IDialogService dialogs, PrintService print, string driver, string fromIso, string toIso)
    {
        _api = api;
        _dialogs = dialogs;
        _print = print;
        _driver = driver;
        _fromIso = fromIso;
        _toIso = toIso;
        newDailyDayText = DriverSettlementRules.DayToBr(toIso);
    }

    public string Title => $"Detalhes - {_driver}";
    public string PeriodText => $"{DriverSettlementRules.DayToBr(_fromIso)} a {DriverSettlementRules.DayToBr(_toIso)}";

    public ObservableCollection<DriverDailyRowViewModel> Dailies { get; } = new();
    public ObservableCollection<DriverDeliveryRowViewModel> Deliveries { get; } = new();

    public bool HasDailies => Dailies.Count > 0;
    public bool HasDeliveries => Deliveries.Count > 0;
    public bool CanEditDefaults => _driverId != null;

    [ObservableProperty] private string defaultCommissionText = "";
    [ObservableProperty] private string dailyRateText = "";
    [ObservableProperty] private string newDailyDayText = "";
    [ObservableProperty] private string newDailyAmountText = "";

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(PendingText), nameof(CanSettle))]
    private decimal pending;

    public string PendingText => DriverSettlementRules.Money(Pending);
    public bool CanSettle => Pending > 0;

    /// <summary>true quando o acerto foi pago (a janela fecha e a lista recarrega).</summary>
    public bool Settled { get; private set; }

    public event Action? CloseRequested;

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        var d = await _api.GetDriverDetailsAsync(_driver, _fromIso, _toIso);
        _loading = true;
        try
        {
            _driverId = d.DriverId;
            DefaultCommissionText = d.DefaultCommission.ToString("0.00", PtBr);
            DailyRateText = d.DailyRate.ToString("0.00", PtBr);
            if (string.IsNullOrWhiteSpace(NewDailyAmountText) && d.DailyRate > 0)
                NewDailyAmountText = d.DailyRate.ToString("0.00", PtBr);
            Dailies.Clear();
            foreach (var e in d.Dailies) Dailies.Add(new DriverDailyRowViewModel(e, SaveDailyAsync));
            Deliveries.Clear();
            foreach (var e in d.Deliveries) Deliveries.Add(new DriverDeliveryRowViewModel(e, SaveCommissionAsync));
        }
        finally { _loading = false; }

        OnPropertyChanged(nameof(HasDailies));
        OnPropertyChanged(nameof(HasDeliveries));
        OnPropertyChanged(nameof(CanEditDefaults));
        RecomputePending();
    }

    private void RecomputePending() =>
        Pending = Deliveries.Where(x => !x.Paid).Sum(x => x.Commission) + Dailies.Where(x => !x.Paid).Sum(x => x.Amount);

    // Edições nas linhas: grava na hora; se falhar, mostra o erro e recarrega para voltar ao valor do servidor.
    private async Task SaveCommissionAsync(DriverDeliveryRowViewModel row)
    {
        if (_loading || row.Paid) return;
        if (!PriceAdjustment.TryParseAmount(row.CommissionText, out var value) || value < 0)
        {
            ErrorMessage = "Comissão inválida.";
            return;
        }
        try
        {
            await _api.SetDriverCommissionAsync(row.Id, value);
            row.Commission = value;
            ErrorMessage = null;
            RecomputePending();
        }
        catch (Exception ex)
        {
            ErrorMessage = GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message);
            await ReloadAsync();
        }
    }

    private async Task SaveDailyAsync(DriverDailyRowViewModel row)
    {
        if (_loading || row.Paid) return;
        if (!PriceAdjustment.TryParseAmount(row.AmountText, out var value) || value < 0)
        {
            ErrorMessage = "Diária inválida.";
            return;
        }
        try
        {
            await _api.SetDriverDailyAsync(_driver, row.Day, value);
            ErrorMessage = null;
            await ReloadAsync(); // valor 0 remove a diária; recarregar mantém a lista certa
        }
        catch (Exception ex)
        {
            ErrorMessage = GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message);
            await ReloadAsync();
        }
    }

    [RelayCommand]
    private async Task AddDailyAsync()
    {
        if (!DriverSettlementRules.TryBrToIso(NewDailyDayText, out var day)) { ErrorMessage = "Dia inválido (use dd/mm/aaaa)."; return; }
        if (string.CompareOrdinal(day, _fromIso) < 0 || string.CompareOrdinal(day, _toIso) > 0)
        { ErrorMessage = "O dia da diária precisa estar dentro do período."; return; }
        if (!PriceAdjustment.TryParseAmount(NewDailyAmountText, out var amount) || amount <= 0)
        { ErrorMessage = "Informe o valor da diária."; return; }

        await RunBusyAsync(async () =>
        {
            await _api.SetDriverDailyAsync(_driver, day, amount);
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task SaveDefaultsAsync()
    {
        if (_driverId is null) return;
        if (!PriceAdjustment.TryParseAmount(DefaultCommissionText, out var commission) || commission < 0)
        { ErrorMessage = "Comissão padrão inválida."; return; }
        if (!PriceAdjustment.TryParseAmount(DailyRateText, out var rate) || rate < 0)
        { ErrorMessage = "Diária padrão inválida."; return; }

        await RunBusyAsync(async () =>
        {
            await _api.UpdateDriverPayAsync(_driverId, rate, commission);
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task SettleAsync()
    {
        if (!CanSettle) return;
        var total = DriverSettlementRules.Money(Pending);
        if (!_dialogs.Confirm(
                $"Pagar {total} a {_driver} (período {PeriodText})?\nO valor sai do caixa aberto e não pode ser desfeito aqui.",
                "Realizar acerto")) return;

        DriverSettleResult? result = null;
        await RunBusyAsync(async () => result = await _api.SettleDriverAsync(_driver, _fromIso, _toIso));
        if (result is null) return;

        Settled = true;
        _dialogs.Info($"Acerto realizado: {DriverSettlementRules.Money(result.Total)} para {_driver}.", "Acerto de entregador");
        CloseRequested?.Invoke();
    }

    [RelayCommand]
    private void Print()
    {
        var lines = new List<string>
        {
            "ACERTO DE ENTREGADOR", _driver, $"Período: {PeriodText}", new string('-', 32),
        };
        foreach (var d in Dailies)
            lines.Add($"Diária {d.DayText}  {DriverSettlementRules.Money(d.Amount)}");
        foreach (var e in Deliveries)
            lines.Add($"#{e.NumberText} {e.DayText} {e.Neighborhood}  {DriverSettlementRules.Money(e.Commission)}  {e.StatusText}");
        lines.Add(new string('-', 32));
        lines.Add($"A pagar: {PendingText}");
        _print.PrintReceipt($"Acerto — {_driver}", lines, preview: true);
    }

    [RelayCommand]
    private void Cancel() => CloseRequested?.Invoke();
}
