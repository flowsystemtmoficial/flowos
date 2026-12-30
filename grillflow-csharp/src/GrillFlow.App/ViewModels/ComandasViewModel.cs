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
    private readonly BrandingService _branding;
    private readonly System.Globalization.CultureInfo _pt = System.Globalization.CultureInfo.GetCultureInfo("pt-BR");
    private const string AllCategories = "Todos";

    public ObservableCollection<Comanda> Comandas { get; } = new();
    public ObservableCollection<MenuItem> Menu { get; } = new();
    public ObservableCollection<MenuItem> FilteredMenu { get; } = new();
    public ObservableCollection<string> Categories { get; } = new();
    public ObservableCollection<GrillOrder> Orders { get; } = new();
    public ObservableCollection<MesaOrderLine> OrderLines { get; } = new();

    [ObservableProperty]
    private Comanda? selected;

    [ObservableProperty]
    private string menuSearch = "";

    [ObservableProperty]
    private string selectedCategory = AllCategories;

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
    private bool hasComandas;

    [ObservableProperty]
    private bool hasSelection;

    [ObservableProperty]
    private bool hasOrderLines;

    /// <summary>Falso para garçom e cozinheiro: esconde o fechamento da comanda.</summary>
    public bool CanHandleMoney { get; }

    public ComandasViewModel(
        GrillApiService api,
        SyncEngineAdapter sync,
        IDialogService dialogs,
        PrintService print,
        PrinterSettingsService printSettings,
        BrandingService branding,
        ISessionStore session)
    {
        CanHandleMoney = GrillAccess.CanHandleMoney(session);
        _branding = branding;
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

    partial void OnMenuSearchChanged(string value) => ApplyMenuFilter();

    partial void OnSelectedCategoryChanged(string value) => ApplyMenuFilter();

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
                    Note = MenuOptionRules.KitchenNote(item.Opcoes, item.Observacao),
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

    private void RebuildCategories()
    {
        var keep = SelectedCategory;
        Categories.Clear();
        Categories.Add(AllCategories);
        foreach (var c in Menu.Select(m => m.Categoria).Where(c => !string.IsNullOrWhiteSpace(c))
                     .Distinct(StringComparer.OrdinalIgnoreCase).OrderBy(c => c, StringComparer.OrdinalIgnoreCase))
            Categories.Add(c);
        SelectedCategory = Categories.Contains(keep) ? keep : AllCategories;
    }

    private void ApplyMenuFilter()
    {
        var q = MenuSearch?.Trim() ?? "";
        IEnumerable<MenuItem> src = Menu;
        if (!string.IsNullOrWhiteSpace(SelectedCategory) &&
            !string.Equals(SelectedCategory, AllCategories, StringComparison.OrdinalIgnoreCase))
            src = src.Where(m => string.Equals(m.Categoria, SelectedCategory, StringComparison.OrdinalIgnoreCase));
        if (!string.IsNullOrWhiteSpace(q))
            src = src.Where(m =>
                TextSearch.ContainsIgnoreDiacritics(m.Nome, q) ||
                TextSearch.ContainsIgnoreDiacritics(m.Categoria, q));

        FilteredMenu.Clear();
        foreach (var item in src) FilteredMenu.Add(item);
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
        RebuildCategories();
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
    private Task AddItemAsync(MenuItem? menuItem) => AddLineAsync(menuItem, 1, null, null);

    /// <summary>Botão "opções" do card: variações, adicionais, observação e quantidade.</summary>
    [RelayCommand]
    private async Task AddItemWithNoteAsync(MenuItem? menuItem)
    {
        if (Selected == null || menuItem == null) return;
        var picked = _dialogs.PickItemOptions(menuItem);
        if (picked == null) return;
        await AddLineAsync(menuItem, picked.Qty, picked.Note, picked.Options);
    }

    private async Task AddLineAsync(MenuItem? menuItem, int qty, string? note, IReadOnlyList<ChosenOption>? options)
    {
        if (Selected == null || menuItem == null) return;
        var comandaId = Selected.Id;
        if (string.IsNullOrWhiteSpace(comandaId))
        {
            ErrorMessage = "Comanda sem identificador — atualize a lista e tente de novo.";
            return;
        }

        qty = Math.Clamp(qty, 1, 99);
        var cleanNote = string.IsNullOrWhiteSpace(note) ? null : note.Trim();
        var unit = MenuOptionRules.UnitPrice(menuItem.Preco, options);
        if (unit <= 0)
        {
            ErrorMessage = "Item sem preço válido.";
            return;
        }

        var line = new Dictionary<string, object?>
        {
            ["id"] = menuItem.Id,
            ["menuItemId"] = menuItem.Id,
            ["nome"] = menuItem.Nome,
            ["quantidade"] = qty,
            ["qtd"] = qty,
            ["preco"] = unit,
        };
        if (cleanNote != null) line["observacao"] = cleanNote;
        if (options is { Count: > 0 })
            line["opcoes"] = options.Select(o => new Dictionary<string, object?>
            {
                ["grupo"] = o.Grupo,
                ["nome"] = o.Nome,
                ["preco"] = o.Preco,
                ["tipo"] = o.Tipo,
            }).ToList();
        var items = new[] { line };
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
                    [new KitchenTicketLine(menuItem.Nome, qty, MenuOptionRules.KitchenNote(options, cleanNote))]);
            }
            await LoadCoreAsync();
        });
    }

    [RelayCommand]
    private async Task CloseAsync()
    {
        if (Selected == null || !CanHandleMoney) return;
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

        // Snapshot antes de fechar: depois disso a seleção e as linhas são limpas.
        var number = Selected.ComandaNumber;
        var customer = string.IsNullOrWhiteSpace(Selected.CustomerName) ? null : Selected.CustomerName!.Trim();
        var receiptLines = OrderLines
            .Select(l => new ConsumptionLine(l.Nome, l.Quantidade, l.UnitPrice, l.LineTotal))
            .ToList();
        var subtotal = receiptLines.Sum(l => l.LineTotal);
        if (subtotal <= 0) subtotal = Selected.Total;

        var closed = false;
        var queuedOffline = false;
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
            closed = true;
            queuedOffline = result.QueuedOffline;
            Selected = null;
            await LoadCoreAsync();
        });

        if (!closed) return;
        var fee = payment.ServiceFee;
        var discount = payment.Discount;
        AskAndPrintClosedComanda(new ConsumptionReceipt
        {
            StoreName = string.IsNullOrWhiteSpace(_branding.AppName) ? "GrillFlow" : _branding.AppName,
            Label = $"Comanda #{number}",
            CustomerName = customer,
            ClosedAt = DateTime.Now,
            GuestCount = 1,
            Lines = receiptLines,
            Subtotal = subtotal,
            ServiceFee = fee,
            Discount = discount,
            Total = Math.Max(0m, subtotal + fee - discount),
            PaymentMethodName = payment.PaymentMethodName,
            OfflinePending = queuedOffline,
        }, number);
    }

    /// <summary>"Comanda fechada! Deseja imprimir?" — respeita a escolha salva em <c>PrintOrderOnClose</c>.</summary>
    private void AskAndPrintClosedComanda(ConsumptionReceipt receipt, int number)
    {
        var settings = _printSettings.Settings;
        var print = settings.PrintOrderOnClose;
        if (print == null)
        {
            var choice = _dialogs.AskPrintOrder("Comanda Fechada!", $"Comanda: #{number}");
            print = choice?.Print ?? false;
            if (choice is { Remember: true })
            {
                settings.PrintOrderOnClose = print;
                _printSettings.Save(settings);
            }
        }

        if (print != true) return;

        try
        {
            _print.PrintConsumptionReceipt(receipt);
        }
        catch (Exception ex)
        {
            GrillFlow.Core.Logging.AppLog.Warn("Comandas", "Falha ao imprimir a comanda fechada", ex);
            _dialogs.Info($"Comanda fechada, mas não foi impressa ({ex.Message}).", "Impressão");
        }
    }
}
