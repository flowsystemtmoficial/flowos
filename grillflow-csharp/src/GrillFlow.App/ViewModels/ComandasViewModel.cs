using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using GrillFlow.Offline;

namespace GrillFlow.App.ViewModels;

public sealed partial class ComandasViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly SyncEngineAdapter _sync;
    private readonly IDialogService _dialogs;
    private readonly PrintService _print;
    private readonly PrinterSettingsService _printSettings;
    private readonly System.Globalization.CultureInfo _pt = System.Globalization.CultureInfo.GetCultureInfo("pt-BR");
    private List<MenuItem> _menuMatches = [];
    private const int MenuPageSize = 5;

    public ObservableCollection<Comanda> Comandas { get; } = new();
    public ObservableCollection<MenuItem> Menu { get; } = new();
    public ObservableCollection<MenuItem> FilteredMenu { get; } = new();
    public ObservableCollection<GrillOrder> Orders { get; } = new();
    public ObservableCollection<MesaOrderLine> OrderLines { get; } = new();

    [ObservableProperty]
    private Comanda? selected;

    [ObservableProperty]
    private MenuItem? selectedMenuItem;

    [ObservableProperty]
    private string menuSearch = "";

    [ObservableProperty]
    private int addQty = 1;

    [ObservableProperty]
    private int menuPageIndex;

    [ObservableProperty]
    private string menuPageText = "1 / 1";

    [ObservableProperty]
    private bool canPrevMenuPage;

    [ObservableProperty]
    private bool canNextMenuPage;

    [ObservableProperty]
    private string openCountText = "0";

    [ObservableProperty]
    private string openTotalText = "R$ 0,00";

    [ObservableProperty]
    private string selectedTitle = "Selecione uma comanda";

    [ObservableProperty]
    private string selectedTotalText = "R$ 0,00";

    [ObservableProperty]
    private string selectedHint = "Abra ou escolha uma comanda à esquerda";

    [ObservableProperty]
    private string addTotalText = "R$ 0,00";

    [ObservableProperty]
    private bool hasComandas;

    [ObservableProperty]
    private bool hasSelection;

    [ObservableProperty]
    private bool hasOrderLines;

    public ComandasViewModel(
        GrillApiService api,
        SyncEngineAdapter sync,
        IDialogService dialogs,
        PrintService print,
        PrinterSettingsService printSettings)
    {
        _api = api;
        _sync = sync;
        _dialogs = dialogs;
        _print = print;
        _printSettings = printSettings;
    }

    partial void OnSelectedChanged(Comanda? value)
    {
        RefreshSelectedUi();
        // Evita RunBusyAsync aninhado (ex.: LoadCore setando Selected) — senão pedidos nunca carregam
        if (!IsBusy)
            _ = RunBusyAsync(ReloadOrdersCoreAsync);
    }

    partial void OnSelectedMenuItemChanged(MenuItem? value) => RefreshAddTotal();

    partial void OnAddQtyChanged(int value) => RefreshAddTotal();

    partial void OnMenuSearchChanged(string value) => ApplyMenuFilter();

    private void RefreshSelectedUi()
    {
        HasSelection = Selected != null;
        if (Selected == null)
        {
            SelectedTitle = "Selecione uma comanda";
            SelectedTotalText = "R$ 0,00";
            SelectedHint = "Abra ou escolha uma comanda à esquerda";
            return;
        }

        SelectedTitle = $"Comanda #{Selected.ComandaNumber}";
        var linesTotal = OrderLines.Sum(l => l.LineTotal);
        var total = linesTotal > 0 ? linesTotal : Selected.Total;
        SelectedTotalText = total.ToString("C", _pt);
        SelectedHint = Selected.DisplayName;
    }

    private void RefreshAddTotal()
    {
        var qty = Math.Max(1, AddQty);
        AddTotalText = ((SelectedMenuItem?.Preco ?? 0m) * qty).ToString("C", _pt);
    }

    private void RefreshKpis()
    {
        OpenCountText = Comandas.Count.ToString();
        OpenTotalText = Comandas.Sum(c => c.Total).ToString("C", _pt);
        HasComandas = Comandas.Count > 0;
    }

    private void RebuildOrderLines()
    {
        OrderLines.Clear();
        foreach (var order in Orders)
        {
            foreach (var item in order.ParsedItems())
            {
                OrderLines.Add(new MesaOrderLine
                {
                    OrderId = order.Id,
                    LineId = item.LineId,
                    Nome = item.Nome,
                    Quantidade = item.EffectiveQty,
                    UnitPrice = item.Preco,
                    LineTotal = item.LineTotal,
                    Status = order.Status,
                    SortKey = order.CreatedAt ?? 0,
                });
            }
        }
        HasOrderLines = OrderLines.Count > 0;

        if (Selected != null)
        {
            var sum = OrderLines.Sum(l => l.LineTotal);
            if (sum > 0 || HasOrderLines)
                Selected.CurrentTotal = sum;
            RefreshSelectedUi();
            RefreshKpis();
        }
    }

    private void ApplyMenuFilter()
    {
        var q = MenuSearch?.Trim() ?? "";
        IEnumerable<MenuItem> src = Menu;
        if (!string.IsNullOrWhiteSpace(q))
        {
            src = Menu.Where(m =>
                TextSearch.ContainsIgnoreDiacritics(m.Nome, q) ||
                TextSearch.ContainsIgnoreDiacritics(m.Categoria, q));
        }

        _menuMatches = src.ToList();
        MenuPageIndex = 0;
        ApplyMenuPage();
    }

    private void ApplyMenuPage()
    {
        var totalPages = Math.Max(1, (int)Math.Ceiling(_menuMatches.Count / (double)MenuPageSize));
        if (MenuPageIndex >= totalPages) MenuPageIndex = totalPages - 1;
        if (MenuPageIndex < 0) MenuPageIndex = 0;

        FilteredMenu.Clear();
        foreach (var item in _menuMatches.Skip(MenuPageIndex * MenuPageSize).Take(MenuPageSize))
            FilteredMenu.Add(item);

        MenuPageText = $"{MenuPageIndex + 1} / {totalPages}";
        CanPrevMenuPage = MenuPageIndex > 0;
        CanNextMenuPage = MenuPageIndex < totalPages - 1;

        if (SelectedMenuItem == null && FilteredMenu.Count > 0)
            SelectedMenuItem = FilteredMenu[0];
        RefreshAddTotal();
    }

    [RelayCommand]
    private void PrevMenuPage()
    {
        if (!CanPrevMenuPage) return;
        MenuPageIndex--;
        ApplyMenuPage();
    }

    [RelayCommand]
    private void NextMenuPage()
    {
        if (!CanNextMenuPage) return;
        MenuPageIndex++;
        ApplyMenuPage();
    }

    [RelayCommand]
    private void BumpQty(string? delta)
    {
        if (!int.TryParse(delta, out var d)) d = 1;
        AddQty = Math.Clamp(AddQty + d, 1, 99);
    }

    [RelayCommand]
    private void SelectMenuItem(MenuItem? item)
    {
        if (item == null) return;
        SelectedMenuItem = item;
    }

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(LoadCoreAsync);

    private async Task LoadCoreAsync()
    {
        var keepId = Selected?.Id;
        Comandas.Clear();
        try
        {
            foreach (var c in await _api.GetComandasAsync()) Comandas.Add(c);
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            foreach (var c in _sync.GetCachedComandas()) Comandas.Add(c);
            ErrorMessage = "Comandas offline — último sync";
        }

        RefreshKpis();
        if (keepId != null)
            Selected = Comandas.FirstOrDefault(c => c.Id == keepId);
        else if (Selected == null && Comandas.Count > 0)
            Selected = Comandas[0];
        RefreshSelectedUi();

        Menu.Clear();
        foreach (var m in await _sync.GetMenuItemsAsync()) Menu.Add(m);
        ApplyMenuFilter();

        await ReloadOrdersCoreAsync();
    }

    [RelayCommand]
    private async Task OpenAsync()
    {
        var name = _dialogs.Prompt("Nome do cliente (opcional):", defaultValue: "");
        var customerName = string.IsNullOrWhiteSpace(name) ? null : name;
        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:comandas:open",
                new { customerName },
                ct => _api.OpenComandaAsync(customerName, ct));
            if (result.QueuedOffline)
                ErrorMessage = result.Message;
            await LoadCoreAsync();
        });
    }

    private async Task ReloadOrdersCoreAsync()
    {
        Orders.Clear();
        OrderLines.Clear();
        HasOrderLines = false;
        if (Selected == null || string.IsNullOrWhiteSpace(Selected.Id))
        {
            RefreshSelectedUi();
            return;
        }

        try
        {
            foreach (var o in await _api.GetComandaOrdersAsync(Selected.Id)) Orders.Add(o);
            RebuildOrderLines();
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            ErrorMessage = "Pedidos da comanda indisponíveis offline";
            RefreshSelectedUi();
        }
    }

    [RelayCommand]
    private async Task AddItemAsync()
    {
        if (Selected == null || SelectedMenuItem == null) return;
        var comandaId = Selected.Id;
        if (string.IsNullOrWhiteSpace(comandaId))
        {
            ErrorMessage = "Comanda sem identificador — atualize a lista e tente de novo.";
            return;
        }

        var qty = Math.Max(1, AddQty);
        var unit = SelectedMenuItem.Preco;
        if (unit <= 0)
        {
            ErrorMessage = "Item sem preço válido.";
            return;
        }

        var items = new[]
        {
            new
            {
                menuItemId = SelectedMenuItem.Id,
                nome = SelectedMenuItem.Nome,
                quantidade = qty,
                qtd = qty,
                preco = unit,
            }
        };
        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:comandas:addItems",
                new { comandaId, items },
                ct => _api.AddComandaItemsAsync(comandaId, items, ct));
            if (result.QueuedOffline)
                ErrorMessage = result.Message;
            else if (_printSettings.Settings.AutoPrintKitchen)
            {
                _print.PrintKitchenTicket(
                    $"Comanda #{Selected?.ComandaNumber}",
                    [new KitchenTicketLine(SelectedMenuItem!.Nome, qty)]);
            }
            AddQty = 1;
            await LoadCoreAsync();
        });
    }

    [RelayCommand]
    private async Task CloseAsync()
    {
        if (Selected == null) return;
        if (!_dialogs.Confirm($"Fechar comanda #{Selected.ComandaNumber}?")) return;

        PdvConfig? config;
        try
        {
            config = await _api.GetConfigAsync();
        }
        catch (Exception ex)
        {
            ErrorMessage = GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message);
            return;
        }

        var payment = _dialogs.PickPayment(config?.PaymentMethods ?? [], $"Pagamento — Comanda #{Selected.ComandaNumber}");
        if (payment == null) return;

        var comandaId = Selected.Id;
        if (string.IsNullOrWhiteSpace(comandaId))
        {
            ErrorMessage = "Comanda sem identificador — atualize a lista e tente de novo.";
            return;
        }

        var paymentPayload = new
        {
            comandaId,
            paymentMethodId = payment.PaymentMethodId,
            paymentMethodName = payment.PaymentMethodName,
            paymentType = payment.PaymentType,
            serviceFee = payment.ServiceFee,
            discount = payment.Discount,
            isOnCredit = payment.IsOnCredit,
        };

        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:comandas:close",
                paymentPayload,
                ct => _api.CloseComandaAsync(comandaId, paymentPayload, ct));
            if (result.QueuedOffline)
                ErrorMessage = result.Message;
            else
                ErrorMessage = null;
            Selected = null;
            await LoadCoreAsync();
        });
    }
}
