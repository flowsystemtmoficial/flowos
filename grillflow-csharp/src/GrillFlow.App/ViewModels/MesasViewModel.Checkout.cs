using System.Collections.ObjectModel;
using System.Windows;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Item da conta na tela de fechar conta: quanto ainda falta pagar e quanto está na cobrança atual.</summary>
public sealed partial class CheckoutItemVm : ObservableObject
{
    public CheckoutItemVm(string lineId, string nome, int qty, decimal unitPrice, decimal total)
    {
        LineId = lineId;
        Nome = nome;
        Qty = qty;
        UnitPrice = unitPrice;
        Total = total;
        remaining = total;
    }

    public string LineId { get; }
    public string Nome { get; }
    public int Qty { get; }
    public decimal UnitPrice { get; }
    public decimal Total { get; }

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(Available), nameof(RemainingText))]
    private decimal remaining;

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(Available))]
    private decimal pending;

    /// <summary>O que ainda pode entrar na cobrança (restante − já escolhido).</summary>
    public decimal Available => TableCheckoutMath.Round(Remaining - Pending);

    public string QtyText => Qty.ToString(System.Globalization.CultureInfo.GetCultureInfo("pt-BR"));
    public string RemainingText => Remaining.ToString("C", System.Globalization.CultureInfo.GetCultureInfo("pt-BR"));
}

/// <summary>Linha da cobrança que está sendo montada (item ou parte dele).</summary>
public sealed class ChargeRowVm(ChargeEntry entry)
{
    public ChargeEntry Entry { get; } = entry;
    public string Name => Entry.Name;
    public string AmountText => Entry.Amount.ToString("C", System.Globalization.CultureInfo.GetCultureInfo("pt-BR"));
}

/// <summary>Pagamento já registrado na mesa.</summary>
public sealed class PaymentRowVm(TablePaymentRecord record, int index)
{
    public TablePaymentRecord Record { get; } = record;
    public string Id => Record.Id;
    public string Title => $"Pagamento {index}";
    public string MethodName => Record.PaymentMethodName ?? Record.PaymentType ?? "";
    public string AmountText => Record.Amount.ToString("C", System.Globalization.CultureInfo.GetCultureInfo("pt-BR"));
}

/// <summary>Forma de pagamento escolhível (botão da coluna direita).</summary>
public sealed partial class PayMethodVm(PaymentMethod method) : ObservableObject
{
    public PaymentMethod Method { get; } = method;
    public string Name => Method.Name;

    [ObservableProperty]
    private bool isSelected;
}

/// <summary>Mesas: fechamento de conta com pagamentos parciais (tela cheia, estilo PDV).</summary>
public sealed partial class MesasViewModel
{
    private const int VisibleMethodCount = 6;
    private const decimal Eps = 0.009m;

    /// <summary>Ajustes de uma conta ainda aberta; <c>OpenedAt</c> impede que passem para o próximo cliente.</summary>
    private sealed record CheckoutAdjustments(
        long? OpenedAt, decimal? Service, decimal Surcharge, decimal Discount, string? DiscountReason);

    /// <summary>Estático porque a tela é recriada a cada navegação.</summary>
    private static readonly Dictionary<int, CheckoutAdjustments> Adjustments = new();

    private readonly List<PayMethodVm> _allMethods = [];
    private decimal _checkoutService;
    private bool _serviceOverridden;
    private decimal _checkoutSurcharge;
    private decimal _checkoutDiscount;
    private decimal _checkoutSubtotal;
    private decimal _checkoutPaid;
    private string? _discountReason;
    /// <summary>A seleção é a automática ("tudo"): o primeiro toque num item recomeça só por ele.</summary>
    private bool _autoSelection;
    /// <summary>O operador escolheu o valor (digitado ou parcela): um refresh não sobrescreve.</summary>
    private bool _amountTyped;
    private bool _settingAmount;

    public ObservableCollection<CheckoutItemVm> CheckoutItems { get; } = new();
    public ObservableCollection<ChargeRowVm> ChargeRows { get; } = new();
    public ObservableCollection<PaymentRowVm> CheckoutPayments { get; } = new();
    public ObservableCollection<PayMethodVm> VisibleMethods { get; } = new();

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(ShowTableScreen))]
    private bool isCheckoutOpen;

    [ObservableProperty]
    private bool isAccountPaid;

    [ObservableProperty]
    private bool showPaymentsModal;

    [ObservableProperty]
    private bool showAllMethods;

    [ObservableProperty]
    private string payAmountText = "";

    [ObservableProperty]
    private string chargeTotalText = "";

    [ObservableProperty]
    private string receiveButtonText = "RECEBER";

    [ObservableProperty]
    private bool isChangeVisible;

    [ObservableProperty]
    private string receivedText = "";

    [ObservableProperty]
    private string changeLabel = "Troco";

    [ObservableProperty]
    private string changeText = "";

    /// <summary>Troco do último recebimento: continua na tela depois de gravar.</summary>
    [ObservableProperty]
    private string lastChangeText = "";

    partial void OnPayAmountTextChanged(string value)
    {
        if (!_settingAmount) _amountTyped = true;
        RefreshAmountTexts();
    }

    partial void OnReceivedTextChanged(string value) => RefreshAmountTexts();

    private void SetPayAmount(string text)
    {
        _settingAmount = true;
        PayAmountText = text;
        _settingAmount = false;
    }

    private void RefreshAmountTexts()
    {
        var amount = TableCheckoutMath.ParseMoney(PayAmountText) ?? 0m;
        ReceiveButtonText = amount > Eps ? $"RECEBER {amount.ToString("C", Pt)}" : "RECEBER";
        var charge = TableCheckoutMath.Round(ChargeRows.Sum(r => r.Entry.Amount));
        ChargeTotalText = (amount > Eps ? amount : charge).ToString("C", Pt);

        // "Recebido" em branco = o cliente entregou o valor exato.
        var received = string.IsNullOrWhiteSpace(ReceivedText) ? amount : TableCheckoutMath.ParseMoney(ReceivedText) ?? 0m;
        var change = TableCheckoutMath.Round(received - amount);
        ChangeLabel = change < -Eps ? "Falta" : "Troco";
        ChangeText = Math.Abs(change).ToString("C", Pt);
    }

    [ObservableProperty]
    private bool hasCharge;

    [ObservableProperty]
    private string checkoutItemsText = "";

    [ObservableProperty]
    private string checkoutServiceText = "";

    [ObservableProperty]
    private string checkoutServiceLabel = "";

    [ObservableProperty]
    private string checkoutExtrasText = "";

    [ObservableProperty]
    private bool hasCheckoutExtras;

    [ObservableProperty]
    private string checkoutTotalText = "";

    [ObservableProperty]
    private string checkoutPaidText = "";

    [ObservableProperty]
    private string checkoutBalanceText = "";

    [ObservableProperty]
    private string paymentsButtonText = "PAGAMENTOS REALIZADOS (0)";

    [ObservableProperty]
    private string payAllLabel = "PAGAR TUDO";

    [ObservableProperty]
    private bool hasCheckoutItems;

    /// <summary>Tela da mesa visível: aberta e sem o fechamento por cima.</summary>
    public bool ShowTableScreen => IsTableScreenOpen && !IsCheckoutOpen;

    partial void OnIsTableScreenOpenChanged(bool value) => OnPropertyChanged(nameof(ShowTableScreen));

    // ── Entrada / saída ─────────────────────────────────────────────────────────

    private async Task OpenCheckoutAsync()
    {
        if (SelectedTable == null) return;
        var tableNo = SelectedTable.TableNumber;

        await RunBusyAsync(async () =>
        {
            // "Em pagamento": a mesa passa a exibir esse status no mapa.
            if (SelectedTable?.StatusKey == "ocupada")
            {
                await _sync.MutateAsync(
                    "grill:requestBill",
                    new { tableNumber = tableNo },
                    ct => _api.RequestBillAsync(tableNo, ct));
                await RefreshCoreAsync(reloadMenu: false);
            }

            await LoadPayMethodsAsync();
            var payments = await ReadTablePaymentsAsync(tableNo);

            RestoreAdjustments(tableNo, payments);
            ReceivedText = "";
            LastChangeText = "";
            IsChangeVisible = false;
            ShowPaymentsModal = false;
            ResetSelection();
            ApplyPayments(payments);
            IsCheckoutOpen = true;
        });
    }

    /// <summary>Serviço, acréscimo e desconto voltam como estavam (desta tela ou do último pagamento).</summary>
    private void RestoreAdjustments(int tableNo, IReadOnlyList<TablePaymentRecord> payments)
    {
        CheckoutAdjustments? saved = null;
        if (Adjustments.TryGetValue(tableNo, out var memo) && memo.OpenedAt == SelectedTable?.OpenedAt)
            saved = memo;

        var last = payments.LastOrDefault();
        var discounted = payments.LastOrDefault(p => p.Discount > 0);
        var service = saved != null ? saved.Service : last?.ServiceOverride;

        _serviceOverridden = service != null;
        _checkoutService = service ?? 0m;
        _checkoutSurcharge = saved?.Surcharge ?? last?.Surcharge ?? 0m;
        _checkoutDiscount = saved?.Discount ?? discounted?.Discount ?? 0m;
        _discountReason = saved != null ? saved.DiscountReason : discounted?.DiscountReason;
    }

    private void SaveAdjustments()
    {
        if (SelectedTable == null) return;
        Adjustments[SelectedTable.TableNumber] = new CheckoutAdjustments(
            SelectedTable.OpenedAt, _serviceOverridden ? _checkoutService : null,
            _checkoutSurcharge, _checkoutDiscount, _discountReason);
    }

    private async Task LoadPayMethodsAsync()
    {
        IReadOnlyList<PaymentMethod> methods;
        try
        {
            var cfg = await _api.GetConfigAsync();
            methods = cfg?.PaymentMethods is { Count: > 0 } list
                ? list.Where(m => m.Active).ToList()
                : OrderScreenViewModel.DefaultPaymentMethods();
        }
        catch
        {
            var cached = _sync.GetCachedPaymentMethods().Where(m => m.Active).ToList();
            methods = cached.Count > 0 ? cached : OrderScreenViewModel.DefaultPaymentMethods();
        }

        _allMethods.Clear();
        _allMethods.AddRange(methods.Select(m => new PayMethodVm(m)));
        ShowAllMethods = false;
        RefreshVisibleMethods();
    }

    private Task<List<TablePaymentRecord>> ReadTablePaymentsAsync(int tableNo)
    {
        var key = tableNo.ToString(System.Globalization.CultureInfo.InvariantCulture);
        return _sync.ReadThroughAsync(
            async ct => (await _api.GetTablePaymentsAsync(tableNo, ct)).ToList(),
            snap => snap.TablePayments.TryGetValue(key, out var list) ? list : [],
            (snap, list) => snap.TablePayments[key] = list);
    }

    private void RefreshVisibleMethods()
    {
        VisibleMethods.Clear();
        foreach (var m in ShowAllMethods ? _allMethods : _allMethods.Take(VisibleMethodCount))
            VisibleMethods.Add(m);
    }

    [RelayCommand]
    private void ToggleMoreMethods()
    {
        ShowAllMethods = !ShowAllMethods;
        RefreshVisibleMethods();
    }

    [RelayCommand]
    private void CheckoutBack()
    {
        // Cortesia de 100%: voltar desfaz, porque a tela "Conta paga" não tem botão de desconto.
        if (SelectedTable != null && CheckoutPayments.Count == 0 && _checkoutDiscount > 0 && CheckoutTotal <= Eps)
            Adjustments.Remove(SelectedTable.TableNumber);
        ChargeRows.Clear();
        ShowPaymentsModal = false;
        ShowSplitModal = false;
        IsCheckoutOpen = false;
    }

    // ── Contas ──────────────────────────────────────────────────────────────────

    private void ApplyPayments(IReadOnlyList<TablePaymentRecord> payments)
    {
        CheckoutPayments.Clear();
        var i = 1;
        foreach (var p in payments) CheckoutPayments.Add(new PaymentRowVm(p, i++));
        _checkoutPaid = TableCheckoutMath.Round(payments.Sum(p => p.Amount));
        RebuildCheckoutItems();
    }

    /// <summary>Recalcula itens, restante por item e totais (também quando o refresh traz pedidos novos).</summary>
    private void RebuildCheckoutItems()
    {
        var paidByLine = CheckoutPayments
            .SelectMany(p => p.Record.Allocations)
            .Where(a => !string.IsNullOrWhiteSpace(a.LineId))
            .GroupBy(a => a.LineId!)
            .ToDictionary(g => g.Key, g => g.Sum(a => a.Amount));

        var pendingByLine = ChargeRows
            .Where(r => r.Entry.LineId != null)
            .GroupBy(r => r.Entry.LineId!)
            .ToDictionary(g => g.Key, g => g.Sum(r => r.Entry.Amount));

        CheckoutItems.Clear();
        var index = 0;
        foreach (var line in OrderLines)
        {
            var key = string.IsNullOrWhiteSpace(line.LineId) ? $"n{index}:{line.Nome}" : line.LineId!;
            index++;
            var remaining = TableCheckoutMath.Round(line.LineTotal - (paidByLine.TryGetValue(key, out var p) ? p : 0m));
            if (remaining <= Eps) continue;
            CheckoutItems.Add(new CheckoutItemVm(key, line.Nome, line.Quantidade, line.UnitPrice, line.LineTotal)
            {
                Remaining = remaining,
                Pending = pendingByLine.TryGetValue(key, out var pend) ? Math.Min(pend, remaining) : 0m,
            });
        }

        _checkoutSubtotal = TableCheckoutMath.Round(OrderLines.Sum(l => l.LineTotal));
        if (!_serviceOverridden)
        {
            _checkoutService = _orgSettings.ServiceFeeEnabled
                ? TableCheckoutMath.Round(_checkoutSubtotal * _orgSettings.ServiceFeePercent / 100m)
                : 0m;
        }
        if (_autoSelection) SelectEverything();
        else RecalcCheckoutTotals();
    }

    private decimal CheckoutTotal =>
        TableCheckoutMath.Total(_checkoutSubtotal, _checkoutService, _checkoutSurcharge, _checkoutDiscount);

    private decimal CheckoutBalance => TableCheckoutMath.Balance(CheckoutTotal, _checkoutPaid);

    private void RecalcCheckoutTotals()
    {
        var total = CheckoutTotal;
        var balance = TableCheckoutMath.Balance(total, _checkoutPaid);

        CheckoutItemsText = _checkoutSubtotal.ToString("C", Pt);
        CheckoutServiceLabel = _orgSettings.ServiceFeeEnabled
            ? $"Serviço ({_orgSettings.ServiceFeePercent:0.##} %)"
            : "Serviço";
        CheckoutServiceText = _checkoutService.ToString("C", Pt);
        HasCheckoutExtras = _checkoutSurcharge > 0 || _checkoutDiscount > 0;
        CheckoutExtrasText = string.Join(" · ", new[]
        {
            _checkoutSurcharge > 0 ? $"Acréscimo {_checkoutSurcharge.ToString("C", Pt)}" : null,
            _checkoutDiscount > 0 ? $"Desconto −{_checkoutDiscount.ToString("C", Pt)}" : null,
        }.Where(x => x != null));
        CheckoutTotalText = total.ToString("C", Pt);
        CheckoutPaidText = _checkoutPaid.ToString("C", Pt);
        CheckoutBalanceText = balance.ToString("C", Pt);
        PaymentsButtonText = $"PAGAMENTOS REALIZADOS ({CheckoutPayments.Count})";
        PayAllLabel = CheckoutPayments.Count > 0 ? "PAGAR RESTANTE" : "PAGAR TUDO";
        HasCheckoutItems = CheckoutItems.Count > 0;
        // Conta zerada (cortesia de 100%) não tem pagamento para registrar.
        IsAccountPaid = balance <= Eps && (CheckoutPayments.Count > 0 || (OrderLines.Count > 0 && total <= Eps));

        HasCharge = ChargeRows.Count > 0;
        RefreshAmountTexts();
    }

    // ── Cobrança atual (centro) ─────────────────────────────────────────────────

    private void AddToCharge(CheckoutItemVm item, decimal amount)
    {
        amount = TableCheckoutMath.Round(Math.Min(amount, item.Available));
        if (amount <= Eps) return;

        var existing = ChargeRows.FirstOrDefault(r => r.Entry.LineId == item.LineId);
        if (existing != null)
        {
            var idx = ChargeRows.IndexOf(existing);
            ChargeRows[idx] = new ChargeRowVm(existing.Entry with { Amount = existing.Entry.Amount + amount });
        }
        else
        {
            ChargeRows.Add(new ChargeRowVm(new ChargeEntry(item.LineId, item.Nome, amount)));
        }
        item.Pending += amount;
        SyncPayAmountToCharge();
        RecalcCheckoutTotals();
    }

    private void SyncPayAmountToCharge()
    {
        var charge = TableCheckoutMath.Round(ChargeRows.Sum(r => r.Entry.Amount));
        SetPayAmount(charge > 0 ? charge.ToString("N2", Pt) : "");
    }

    /// <summary>Volta ao padrão: tudo o que falta selecionado, com o saldo como valor.</summary>
    private void ResetSelection()
    {
        _autoSelection = true;
        _amountTyped = false;
        ClearCharge();
        SetPayAmount("");
    }

    private void SelectEverything()
    {
        var typed = _amountTyped ? PayAmountText : null;
        ClearCharge();
        foreach (var item in CheckoutItems.ToList())
            AddToCharge(item, item.Available);
        var balance = CheckoutBalance;
        SetPayAmount(typed ?? (balance > Eps ? balance.ToString("N2", Pt) : ""));
        RecalcCheckoutTotals();
    }

    private void BeginManualSelection()
    {
        if (!_autoSelection) return;
        _autoSelection = false;
        ClearCharge();
        SetPayAmount("");
        RecalcCheckoutTotals();
    }

    [RelayCommand]
    private void AddOneToCharge(CheckoutItemVm? item)
    {
        if (item == null) return;
        BeginManualSelection();
        AddToCharge(item, item.UnitPrice);
    }

    [RelayCommand]
    private void AddAllToCharge(CheckoutItemVm? item)
    {
        if (item == null) return;
        BeginManualSelection();
        AddToCharge(item, item.Available);
    }

    [RelayCommand]
    private void RemoveChargeRow(ChargeRowVm? row)
    {
        if (row == null) return;
        _autoSelection = false;
        ChargeRows.Remove(row);
        var item = CheckoutItems.FirstOrDefault(i => i.LineId == row.Entry.LineId);
        if (item != null) item.Pending = Math.Max(0m, item.Pending - row.Entry.Amount);
        SyncPayAmountToCharge();
        RecalcCheckoutTotals();
    }

    private void ClearCharge()
    {
        ChargeRows.Clear();
        foreach (var i in CheckoutItems) i.Pending = 0m;
    }

    /// <summary>"Pagar tudo / Pagar restante": coloca todos os itens pendentes na cobrança, com o saldo como valor.</summary>
    [RelayCommand]
    private void PayAll()
    {
        ResetSelection();
        SelectEverything();
    }

    // ── Dividir (modal Quantidade / Valor) ──────────────────────────────────────

    private CheckoutItemVm? _splitItem;
    private decimal _splitBase;

    [ObservableProperty]
    private bool showSplitModal;

    [ObservableProperty]
    private string splitTitle = "";

    [ObservableProperty]
    private string splitTotalText = "";

    [ObservableProperty]
    private string splitPaidText = "";

    [ObservableProperty]
    private string splitBalanceText = "";

    [ObservableProperty]
    private bool splitIsQuantity = true;

    [ObservableProperty]
    private string splitPartsText = "2";

    [ObservableProperty]
    private string splitValueText = "";

    [ObservableProperty]
    private string splitResultText = "—";

    [ObservableProperty]
    private bool splitCanConfirm;

    [ObservableProperty]
    private string splitHint = "";

    partial void OnSplitIsQuantityChanged(bool value) => RecalcSplit();
    partial void OnSplitPartsTextChanged(string value) => RecalcSplit();
    partial void OnSplitValueTextChanged(string value) => RecalcSplit();

    private decimal? _splitResult;

    /// <summary>Resultado da divisão: valor desta parcela ("Valor a pagar"), ou null se os dados forem inválidos.</summary>
    private void RecalcSplit()
    {
        decimal? result = null;
        var hint = "";
        if (_splitBase > Eps)
        {
            if (SplitIsQuantity)
            {
                if (int.TryParse(SplitPartsText, out var n) && n is >= 1 and <= 99)
                    result = TableCheckoutMath.Split(_splitBase, n)[0];
                else
                    hint = "Informe de 1 a 99 pessoas.";
            }
            else
            {
                var v = TableCheckoutMath.ParseMoney(SplitValueText, _splitBase);
                if (v is not decimal value || value <= Eps)
                    hint = "Informe o valor a pagar (R$ ou %).";
                else if (value > _splitBase + Eps)
                    hint = $"O valor passa do saldo ({_splitBase.ToString("C", Pt)}).";
                else
                    result = value;
            }
        }

        _splitResult = result;
        SplitResultText = result is decimal r ? r.ToString("C", Pt) : "—";
        SplitHint = hint;
        SplitCanConfirm = result != null;
    }

    private void OpenSplit(string title, decimal total, decimal paid, decimal balance, CheckoutItemVm? item)
    {
        _splitItem = item;
        _splitBase = TableCheckoutMath.Round(balance);
        SplitTitle = title;
        SplitTotalText = total.ToString("C", Pt);
        SplitPaidText = paid.ToString("C", Pt);
        SplitBalanceText = balance.ToString("C", Pt);
        SplitPartsText = "2";
        SplitValueText = "";
        SplitIsQuantity = true;
        RecalcSplit();
        ShowSplitModal = true;
    }

    /// <summary>"Dividir tudo": divide o saldo da mesa; uma parcela vai para "Valor a pagar".</summary>
    [RelayCommand]
    private void DivideAll()
    {
        var balance = CheckoutBalance;
        if (balance <= Eps) return;
        OpenSplit("Dividir conta", CheckoutTotal, _checkoutPaid, balance, item: null);
    }

    /// <summary>"Dividir" num item: uma parcela do item entra na cobrança.</summary>
    [RelayCommand]
    private void DivideItem(CheckoutItemVm? item)
    {
        if (item == null) return;
        var free = _autoSelection ? item.Remaining : item.Available;
        if (free <= Eps) return;
        OpenSplit($"Dividir {item.Nome}", item.Total, TableCheckoutMath.Round(item.Total - item.Remaining),
            free, item);
    }

    [RelayCommand]
    private void SelectSplitQuantity() => SplitIsQuantity = true;

    [RelayCommand]
    private void SelectSplitValue() => SplitIsQuantity = false;

    [RelayCommand]
    private void IncrementSplitParts()
    {
        var n = int.TryParse(SplitPartsText, out var cur) ? cur : 1;
        SplitPartsText = Math.Min(99, n + 1).ToString();
    }

    [RelayCommand]
    private void DecrementSplitParts()
    {
        var n = int.TryParse(SplitPartsText, out var cur) ? cur : 2;
        SplitPartsText = Math.Max(1, n - 1).ToString();
    }

    [RelayCommand]
    private void CancelSplit() => ShowSplitModal = false;

    [RelayCommand]
    private void ConfirmSplit()
    {
        if (_splitResult is not decimal amount || amount <= Eps) return;

        if (_splitItem != null)
        {
            BeginManualSelection();
            AddToCharge(_splitItem, amount);
        }
        else
        {
            _autoSelection = false;
            ClearCharge();
            PayAmountText = amount.ToString("N2", Pt);
            RecalcCheckoutTotals();
        }
        ShowSplitModal = false;
    }

    // ── Desconto / acréscimo / serviço ──────────────────────────────────────────

    [RelayCommand]
    private void SetDiscount()
    {
        if (!GrillAccess.CanGiveDiscount(_session))
        {
            _dialogs.Info("Você não tem permissão para dar desconto. Peça a um administrador.");
            return;
        }
        var v = AskMoney("Desconto (R$ ou %):", _checkoutDiscount);
        if (v is not decimal d) return;
        string? reason = null;
        if (d > 0)
        {
            reason = _dialogs.Prompt("Motivo do desconto:", "Desconto", _discountReason ?? "")?.Trim();
            if (reason == null) return;
            if (reason.Length == 0)
            {
                _dialogs.Info("Informe o motivo para dar o desconto.");
                return;
            }
        }
        _checkoutDiscount = d;
        _discountReason = reason;
        SaveAdjustments();
        RecalcAfterAdjust();
    }

    [RelayCommand]
    private void SetSurcharge()
    {
        var v = AskMoney("Acréscimo (R$ ou %):", _checkoutSurcharge);
        if (v is not decimal d) return;
        _checkoutSurcharge = d;
        SaveAdjustments();
        RecalcAfterAdjust();
    }

    [RelayCommand]
    private void SetService()
    {
        var v = AskMoney("Taxa de serviço (R$ ou %):", _checkoutService);
        if (v is not decimal d) return;
        _checkoutService = d;
        _serviceOverridden = true;
        SaveAdjustments();
        RecalcAfterAdjust();
    }

    /// <summary>O total mudou: com "tudo" selecionado, o valor a receber acompanha.</summary>
    private void RecalcAfterAdjust()
    {
        if (!_autoSelection)
        {
            RecalcCheckoutTotals();
            return;
        }
        _amountTyped = false;
        RecalcCheckoutTotals();
        SelectEverything();
    }

    private decimal? AskMoney(string message, decimal current)
    {
        var text = _dialogs.Prompt(message, "Fechar conta", current > 0 ? current.ToString("N2", Pt) : "0");
        if (text == null) return null;
        var parsed = TableCheckoutMath.ParseMoney(text, _checkoutSubtotal);
        if (parsed == null)
        {
            _dialogs.Info("Valor inválido. Use um número (10,50) ou percentual (10%).");
            return null;
        }
        return parsed;
    }

    // ── Pagamentos ──────────────────────────────────────────────────────────────

    [RelayCommand]
    private void SelectPayMethod(PayMethodVm? method)
    {
        if (method == null) return;
        foreach (var m in _allMethods) m.IsSelected = ReferenceEquals(m, method);
        ReceivedText = "";
        IsChangeVisible = method.Method.AllowsChange;
    }

    /// <summary>Fiado exige cliente: escolhe um cadastrado ou cria pelo nome. Null = desistiu.</summary>
    private async Task<string?> AskCreditCustomerAsync()
    {
        List<Customer> customers;
        try
        {
            customers = (await _api.GetCustomersAsync()).ToList();
        }
        catch (Exception ex) when (GrillFlow.Offline.NetworkErrors.IsTransient(ex))
        {
            customers = _sync.GetCachedCustomers(); // cliente novo só com internet
        }
        var names = customers.Select(c => c.Name).Distinct().ToList();
        var name = _dialogs.PickOrType("Nome do cliente do fiado:", "Fiado", names, TableIdent?.Trim() ?? "")?.Trim();
        if (name == null) return null;
        if (name.Length == 0)
        {
            _dialogs.Info("Informe o nome do cliente para vender fiado.");
            return null;
        }
        var existing = customers.FirstOrDefault(c => string.Equals(c.Name.Trim(), name, StringComparison.CurrentCultureIgnoreCase));
        return existing?.Id ?? await _api.CreateCustomerAsync(new CustomerDraft(name, "").ToPayload());
    }

    [RelayCommand]
    private async Task AddPaymentAsync()
    {
        if (SelectedTable == null) return;
        var method = _allMethods.FirstOrDefault(m => m.IsSelected)?.Method;
        if (method == null)
        {
            ShowToast("Escolha a forma de pagamento");
            return;
        }

        var amount = TableCheckoutMath.ParseMoney(PayAmountText);
        if (amount is not decimal value || value <= Eps)
        {
            ShowToast("Informe o valor a pagar");
            return;
        }

        var balance = CheckoutBalance;
        if (value > balance + Eps)
        {
            _dialogs.Info($"O valor ({value.ToString("C", Pt)}) é maior que o saldo ({balance.ToString("C", Pt)}).");
            return;
        }

        var change = 0m;
        if (method.AllowsChange && !string.IsNullOrWhiteSpace(ReceivedText))
        {
            if (TableCheckoutMath.ParseMoney(ReceivedText) is not decimal received || received < value - Eps)
            {
                ShowToast("O valor recebido é menor que o valor a pagar");
                return;
            }
            change = TableCheckoutMath.Round(received - value);
        }

        var tableNo = SelectedTable.TableNumber;
        // Os itens quitados nunca passam do que foi escolhido (o que sobra do valor é serviço/valor livre).
        var chargeSum = TableCheckoutMath.Round(ChargeRows.Sum(r => r.Entry.Amount));
        var entries = ChargeRows.Count > 0
            ? TableCheckoutMath.Scale(ChargeRows.Select(r => r.Entry).ToList(), Math.Min(value, chargeSum))
            : [];
        var serviceAndSurcharge = _checkoutService + _checkoutSurcharge;
        var discount = _checkoutDiscount;
        var discountReason = discount > 0 ? _discountReason : null;
        var surcharge = _checkoutSurcharge;
        decimal? serviceOverride = _serviceOverridden ? _checkoutService : null;

        await RunBusyAsync(async () =>
        {
            string? customerId = null;
            if (method.IsOnCredit)
            {
                customerId = await AskCreditCustomerAsync();
                if (customerId == null) return;
            }

            var payload = new
            {
                tableNumber = tableNo,
                paymentMethodId = string.IsNullOrWhiteSpace(method.Id) ? null : method.Id,
                paymentMethodName = method.Name,
                paymentType = method.Type,
                isOnCredit = method.IsOnCredit,
                amount = value,
                allocations = entries.Select(a => new { lineId = a.LineId, name = a.Name, amount = a.Amount }).ToList(),
                serviceFee = serviceAndSurcharge,
                discount,
                discountReason,
                customerId,
                surcharge,
                serviceOverride,
            };
            await _sync.MutateAsync(
                "grill:addTablePayment",
                payload,
                ct => _api.AddTablePaymentAsync(tableNo, method, value, entries, serviceAndSurcharge, discount,
                    discountReason, customerId, surcharge, serviceOverride, ct));
            var payments = await ReadTablePaymentsAsync(tableNo);
            foreach (var m in _allMethods) m.IsSelected = false;
            IsChangeVisible = false;
            ReceivedText = "";
            LastChangeText = change > 0 ? $"Troco {change.ToString("C", Pt)}" : "";
            ResetSelection();
            ApplyPayments(payments);
            ShowToast(change > 0 ? LastChangeText : $"Recebido {value.ToString("C", Pt)}");
            await RefreshCoreAsync(reloadMenu: false);
        });
    }

    [RelayCommand]
    private void TogglePaymentsModal() => ShowPaymentsModal = !ShowPaymentsModal;

    [RelayCommand]
    private async Task RemovePaymentAsync(PaymentRowVm? row)
    {
        if (row == null || SelectedTable == null) return;
        if (row.Id.StartsWith("local-", StringComparison.Ordinal))
        {
            _dialogs.Info("Este pagamento ainda não foi enviado. Espere sincronizar e abra o fechamento de novo para removê-lo.");
            return;
        }
        if (!_dialogs.Confirm($"Remover {row.Title} ({row.MethodName} · {row.AmountText})?")) return;
        var tableNo = SelectedTable.TableNumber;

        await RunBusyAsync(async () =>
        {
            await _api.RemoveTablePaymentAsync(tableNo, row.Id);
            var payments = await ReadTablePaymentsAsync(tableNo);
            ApplyPayments(payments);
            if (payments.Count == 0) ShowPaymentsModal = false;
            ShowToast("Pagamento removido");
        });
    }

    // ── Fechar mesa ─────────────────────────────────────────────────────────────

    private ConsumptionReceipt BuildCheckoutReceipt(List<ConsumptionLine> lines, bool offlinePending)
    {
        var table = SelectedTable!;
        var methods = CheckoutPayments
            .Select(p => p.MethodName)
            .Where(n => !string.IsNullOrWhiteSpace(n))
            .Distinct()
            .ToList();
        var storeName = string.IsNullOrWhiteSpace(_branding.AppName) ? "GrillFlow" : _branding.AppName;
        return new ConsumptionReceipt
        {
            StoreName = storeName,
            TableNumber = table.TableNumber,
            CustomerName = string.IsNullOrWhiteSpace(TableIdent) ? null : TableIdent.Trim(),
            WaiterName = NormalizeWaiterName(table.WaiterName) ?? NormalizeWaiterName(SelectedWaiter),
            OpenedAt = ResolveOpenedAt(table),
            ClosedAt = DateTime.Now,
            GuestCount = Math.Max(1, GuestCount),
            Lines = lines,
            Subtotal = _checkoutSubtotal,
            ServiceFee = _checkoutService + _checkoutSurcharge,
            Discount = _checkoutDiscount,
            Total = CheckoutTotal,
            Paid = _checkoutPaid,
            PaymentMethodName = methods.Count == 0 ? null : string.Join(" + ", methods),
            OfflinePending = offlinePending,
        };
    }

    [RelayCommand]
    private async Task PrintCheckoutAsync()
    {
        if (SelectedTable == null) return;
        try
        {
            var lines = await BuildConsumptionLinesAsync(SelectedTable.TableNumber);
            _print.PrintConsumptionReceipt(BuildCheckoutReceipt(lines, offlinePending: false), preview: true);
        }
        catch (Exception ex)
        {
            ErrorMessage = GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message);
        }
    }

    /// <summary>Fecha a mesa: o servidor junta os pagamentos registrados numa única venda.</summary>
    [RelayCommand]
    private async Task FinalizeTableAsync()
    {
        if (SelectedTable == null) return;
        if (!IsAccountPaid || CheckoutBalance > Eps)
        {
            _dialogs.Info($"Ainda há saldo de {CheckoutBalance.ToString("C", Pt)}. Registre os pagamentos antes de fechar a mesa.");
            return;
        }

        var tableNo = SelectedTable.TableNumber;

        await RunBusyAsync(async () =>
        {
            // Outro caixa pode ter mexido nos pagamentos desde que a tela abriu.
            var current = await ReadTablePaymentsAsync(tableNo);
            if (Math.Abs(TableCheckoutMath.Round(current.Sum(p => p.Amount)) - _checkoutPaid) > Eps)
            {
                ResetSelection();
                ApplyPayments(current);
                _dialogs.Info("Os pagamentos desta mesa mudaram em outro caixa. Confira o saldo antes de fechar.");
                return;
            }

            var courtesy = CheckoutPayments.Count == 0 && CheckoutTotal <= Eps;
            var payload = new
            {
                tableNumber = tableNo,
                serviceFee = _checkoutService + _checkoutSurcharge,
                discount = _checkoutDiscount,
                discountReason = _checkoutDiscount > 0 ? _discountReason : null,
                expectedPaid = _checkoutPaid,
                paymentMethodName = courtesy ? "Cortesia" : null,
                paymentType = courtesy ? "courtesy" : null,
            };

            // O cupom é montado antes de fechar: depois disso um refresh pode esvaziar a mesa.
            var lines = await BuildConsumptionLinesAsync(tableNo);
            var receipt = BuildCheckoutReceipt(lines, offlinePending: false);
            var result = await _sync.MutateAsync(
                "grill:closeTable",
                payload,
                ct => _api.CloseTableAsync(tableNo, payload, ct));

            Adjustments.Remove(tableNo);
            receipt.OfflinePending = result.QueuedOffline;
            var printed = _print.PrintConsumptionReceipt(receipt);
            while (!printed && _dialogs.Confirm(
                       $"Mesa {tableNo} fechada, mas o cupom não saiu. Verifique a impressora. Tentar de novo?"))
                printed = _print.PrintConsumptionReceipt(receipt);

            IsCheckoutOpen = false;
            ChargeRows.Clear();
            await RefreshCoreAsync(reloadMenu: false);
            ShowToast(result.QueuedOffline
                ? result.Message ?? "Fechamento salvo offline"
                : printed ? $"Mesa {tableNo} fechada — cupom impresso" : $"Mesa {tableNo} fechada — sem cupom");
        });
    }
}
