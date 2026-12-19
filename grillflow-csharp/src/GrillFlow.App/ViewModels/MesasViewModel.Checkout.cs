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
    [NotifyPropertyChangedFor(nameof(Available), nameof(AvailableText))]
    private decimal remaining;

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(Available), nameof(AvailableText))]
    private decimal pending;

    /// <summary>O que ainda pode entrar na cobrança (restante − já escolhido).</summary>
    public decimal Available => TableCheckoutMath.Round(Remaining - Pending);

    public string QtyText => Qty.ToString("N2", System.Globalization.CultureInfo.GetCultureInfo("pt-BR"));
    public string AvailableText => Available.ToString("C", System.Globalization.CultureInfo.GetCultureInfo("pt-BR"));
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

    private readonly List<PayMethodVm> _allMethods = [];
    private decimal _checkoutService;
    private bool _serviceOverridden;
    private decimal _checkoutSurcharge;
    private decimal _checkoutDiscount;
    private decimal _checkoutSubtotal;
    private decimal _checkoutPaid;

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
            var payments = await _api.GetTablePaymentsAsync(tableNo);

            _serviceOverridden = false;
            _checkoutSurcharge = 0;
            _checkoutDiscount = 0;
            ChargeRows.Clear();
            PayAmountText = "";
            ShowPaymentsModal = false;
            ApplyPayments(payments);
            IsCheckoutOpen = true;
        });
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
            methods = OrderScreenViewModel.DefaultPaymentMethods();
        }

        _allMethods.Clear();
        _allMethods.AddRange(methods.Select(m => new PayMethodVm(m)));
        ShowAllMethods = false;
        RefreshVisibleMethods();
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
        RecalcCheckoutTotals();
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
        IsAccountPaid = CheckoutPayments.Count > 0 && balance <= Eps;

        var charge = TableCheckoutMath.Round(ChargeRows.Sum(r => r.Entry.Amount));
        HasCharge = charge > 0;
        ChargeTotalText = charge.ToString("C", Pt);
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
        PayAmountText = charge > 0 ? charge.ToString("N2", Pt) : "";
    }

    [RelayCommand]
    private void AddOneToCharge(CheckoutItemVm? item)
    {
        if (item == null) return;
        AddToCharge(item, item.UnitPrice);
    }

    [RelayCommand]
    private void AddAllToCharge(CheckoutItemVm? item)
    {
        if (item == null) return;
        AddToCharge(item, item.Available);
    }

    [RelayCommand]
    private void RemoveChargeRow(ChargeRowVm? row)
    {
        if (row == null) return;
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
        ClearCharge();
        foreach (var item in CheckoutItems.ToList())
            AddToCharge(item, item.Available);
        PayAmountText = CheckoutBalance.ToString("N2", Pt);
        RecalcCheckoutTotals();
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
        if (item == null || item.Available <= Eps) return;
        OpenSplit($"Dividir {item.Nome}", item.Total, TableCheckoutMath.Round(item.Total - item.Remaining),
            item.Available, item);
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
            AddToCharge(_splitItem, amount);
        }
        else
        {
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
        var v = AskMoney("Desconto (R$ ou %):", _checkoutDiscount);
        if (v is not decimal d) return;
        _checkoutDiscount = d;
        RecalcCheckoutTotals();
    }

    [RelayCommand]
    private void SetSurcharge()
    {
        var v = AskMoney("Acréscimo (R$ ou %):", _checkoutSurcharge);
        if (v is not decimal d) return;
        _checkoutSurcharge = d;
        RecalcCheckoutTotals();
    }

    [RelayCommand]
    private void SetService()
    {
        var v = AskMoney("Taxa de serviço (R$ ou %):", _checkoutService);
        if (v is not decimal d) return;
        _checkoutService = d;
        _serviceOverridden = true;
        RecalcCheckoutTotals();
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

        var tableNo = SelectedTable.TableNumber;
        // Os itens quitados nunca passam do que foi escolhido (o que sobra do valor é serviço/valor livre).
        var chargeSum = TableCheckoutMath.Round(ChargeRows.Sum(r => r.Entry.Amount));
        var entries = ChargeRows.Count > 0
            ? TableCheckoutMath.Scale(ChargeRows.Select(r => r.Entry).ToList(), Math.Min(value, chargeSum))
            : [];
        var serviceAndSurcharge = _checkoutService + _checkoutSurcharge;
        var discount = _checkoutDiscount;

        await RunBusyAsync(async () =>
        {
            await _api.AddTablePaymentAsync(tableNo, method, value, entries, serviceAndSurcharge, discount);
            var payments = await _api.GetTablePaymentsAsync(tableNo);
            ChargeRows.Clear();
            PayAmountText = "";
            ApplyPayments(payments);
            ShowToast($"Pagamento de {value.ToString("C", Pt)} adicionado");
            await RefreshCoreAsync(reloadMenu: false);
        });
    }

    [RelayCommand]
    private void TogglePaymentsModal() => ShowPaymentsModal = !ShowPaymentsModal;

    [RelayCommand]
    private async Task RemovePaymentAsync(PaymentRowVm? row)
    {
        if (row == null || SelectedTable == null) return;
        if (!_dialogs.Confirm($"Remover {row.Title} ({row.MethodName} · {row.AmountText})?")) return;
        var tableNo = SelectedTable.TableNumber;

        await RunBusyAsync(async () =>
        {
            await _api.RemoveTablePaymentAsync(tableNo, row.Id);
            var payments = await _api.GetTablePaymentsAsync(tableNo);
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
            _print.PrintConsumptionReceipt(BuildCheckoutReceipt(lines, offlinePending: false));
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
        var payload = new
        {
            tableNumber = tableNo,
            serviceFee = _checkoutService + _checkoutSurcharge,
            discount = _checkoutDiscount,
        };

        await RunBusyAsync(async () =>
        {
            var lines = await BuildConsumptionLinesAsync(tableNo);
            var result = await _sync.MutateAsync(
                "grill:closeTable",
                payload,
                ct => _api.CloseTableAsync(tableNo, payload, ct));

            _print.PrintConsumptionReceipt(BuildCheckoutReceipt(lines, result.QueuedOffline));

            IsCheckoutOpen = false;
            ChargeRows.Clear();
            await RefreshCoreAsync(reloadMenu: false);
            ShowToast(result.QueuedOffline
                ? result.Message ?? "Fechamento salvo offline"
                : $"Mesa {tableNo} fechada — cupom impresso");
        });
    }
}
