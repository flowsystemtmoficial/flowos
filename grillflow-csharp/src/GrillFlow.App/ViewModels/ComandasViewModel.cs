using System.Collections.ObjectModel;
using System.Windows.Threading;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using GrillFlow.Offline;

namespace GrillFlow.App.ViewModels;

public sealed partial class ComandasViewModel : OrderPadViewModel
{
    private readonly BrandingService _branding;
    private readonly INavigationService _nav;

    /// <summary>Recarregando a lista: a seleção some e volta sozinha, sem perguntar pelo carrinho.</summary>
    private bool _reloading;
    /// <summary>Comanda dona dos itens não enviados.</summary>
    private Comanda? _cartOwner;

    public ObservableCollection<Comanda> Comandas { get; } = new();

    [ObservableProperty]
    private Comanda? selected;

    [ObservableProperty]
    private string selectedTotalText = "R$ 0,00";

    [ObservableProperty]
    private bool hasSelection;

    public ComandasViewModel(
        GrillApiService api,
        SyncEngineAdapter sync,
        IDialogService dialogs,
        INavigationService nav,
        PrintService print,
        PrinterSettingsService printSettings,
        BrandingService branding,
        ISessionStore session)
        : base(api, sync, dialogs, print, printSettings, session)
    {
        _nav = nav;
        _branding = branding;
    }

    protected override bool HasTarget => Selected != null;

    protected override void OnNoTarget() => ErrorMessage = "Abra ou selecione uma comanda para lançar itens.";

    protected override void OnCartChanged() => _cartOwner = CartLines.Count > 0 ? _cartOwner ?? Selected : null;

    public void Attach() => _nav.LeaveGuard = ConfirmLeaveAsync;

    public void Detach()
    {
        if (_nav.LeaveGuard == (Func<Task<bool>>)ConfirmLeaveAsync) _nav.LeaveGuard = null;
    }

    partial void OnSelectedChanged(Comanda? value)
    {
        RefreshSelectedUi();
        if (_reloading) return;

        if (_cartOwner != null && value != null && value.Id != _cartOwner.Id)
        {
            // Depois que o seletor terminar de trocar: perguntar aqui dentro briga com o binding.
            Dispatcher.CurrentDispatcher.BeginInvoke(new Action(async () => await SwitchWithCartAsync(value.Id)));
            return;
        }

        // Evita RunBusyAsync aninhado (ex.: LoadCore setando Selected) — senão pedidos nunca carregam
        if (!IsBusy)
            _ = RunBusyAsync(ReloadOrdersCoreAsync);
    }

    private async Task SwitchWithCartAsync(string targetId)
    {
        SelectSilently(_cartOwner?.Id);
        if (!await ConfirmLeaveAsync()) return;
        Selected = Comandas.FirstOrDefault(c => c.Id == targetId);
    }

    private void SelectSilently(string? comandaId)
    {
        _reloading = true;
        Selected = Comandas.FirstOrDefault(c => c.Id == comandaId);
        _reloading = false;
    }

    /// <summary>Trocar de comanda ou de tela com itens pendentes. False = ficar.</summary>
    private async Task<bool> ConfirmLeaveAsync()
    {
        if (CartLines.Count == 0 || Selected == null) return true;

        switch (_dialogs.AskUnsentItems(
                    $"{Selected.Title}: {CartLines.Sum(l => l.Qtd)} item(ns) ainda não foram para a cozinha.",
                    "Enviar para a cozinha", "Descartar", "Continuar na comanda"))
        {
            case UnsentChoice.Send:
                return await SendCartCoreAsync();
            case UnsentChoice.Discard:
                EmptyCart();
                return true;
            default:
                return false;
        }
    }

    private void RefreshSelectedUi()
    {
        HasSelection = Selected != null;
        CanLaunchItems = Selected != null;
        var sent = OrderLines.Sum(l => l.LineTotal);
        var total = Selected == null ? 0m : sent > 0 ? sent : Selected.Total;
        SelectedTotalText = total.ToString("C", Pt);
    }

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(LoadCoreAsync);

    private async Task LoadCoreAsync()
    {
        var keepId = Selected?.Id;
        var fromServer = false;
        var loaded = await _sync.ReadThroughAsync(
            async ct =>
            {
                var list = (await _api.GetComandasAsync(ct)).ToList();
                fromServer = true;
                return list;
            },
            snap => snap.Comandas,
            (snap, list) => snap.Comandas = list);
        if (!fromServer) ErrorMessage = "Comandas offline — mostrando o que está neste computador";

        _reloading = true;
        Comandas.Clear();
        foreach (var c in loaded) Comandas.Add(c);
        Selected = keepId == null
            ? Comandas.FirstOrDefault()
            : Comandas.FirstOrDefault(c => c.Id == keepId);
        _reloading = false;

        // A comanda dos itens pendentes foi recebida em outro caixa.
        if (_cartOwner != null && Comandas.All(c => c.Id != _cartOwner.Id))
        {
            ErrorMessage = $"{_cartOwner.Title} não está mais aberta: os itens não enviados foram descartados.";
            EmptyCart();
        }

        await LoadMenuCategoriesAsync();
        ApplyMenuItems(await _sync.GetMenuItemsAsync());
        await ReloadOrdersCoreAsync();
    }

    private async Task ReloadOrdersCoreAsync()
    {
        var orders = new List<GrillOrder>();
        if (Selected != null && !string.IsNullOrWhiteSpace(Selected.Id))
        {
            var comandaId = Selected.Id;
            orders = await _sync.ReadThroughAsync(
                async ct => (await _api.GetComandaOrdersAsync(comandaId, ct)).ToList(),
                snap => snap.ComandaOrders.TryGetValue(comandaId, out var cached) ? cached : [],
                (snap, list) => snap.ComandaOrders[comandaId] = list);
        }

        ShowSentOrders(orders);
        if (Selected != null && OrderLines.Count > 0)
            Selected.CurrentTotal = OrderLines.Sum(l => l.LineTotal);
        RefreshSelectedUi();
    }

    [RelayCommand]
    private async Task OpenAsync()
    {
        if (!await ConfirmLeaveAsync()) return;

        var tables = new List<int>();
        try
        {
            tables = (await _sync.GetTablesAsync()).Select(t => t.TableNumber).Order().ToList();
        }
        catch (Exception ex)
        {
            // sem a lista de mesas a comanda ainda pode ser aberta
            GrillFlow.Core.Logging.AppLog.Warn("Comandas", "Mesas indisponíveis para a nova comanda", ex);
        }

        var draft = _dialogs.AskNewComanda(tables);
        if (draft == null) return;

        // Id gerado aqui: reenviar a mesma abertura não cria duas comandas.
        var localId = Guid.NewGuid().ToString();
        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:comandas:open",
                new { customerName = draft.CustomerName, tableNumber = draft.TableNumber, localComandaId = localId },
                ct => _api.OpenComandaAsync(draft.CustomerName, draft.TableNumber, localId, ct));
            await LoadCoreAsync();
            var opened = Comandas.FirstOrDefault(c => c.Id == localId) ?? Comandas.LastOrDefault();
            if (opened == null) return;
            SelectSilently(opened.Id);
            await ReloadOrdersCoreAsync();
            if (result.QueuedOffline) ErrorMessage = result.Message;
        });
    }

    protected override async Task<bool> SendCartCoreAsync()
    {
        if (Selected == null || CartLines.Count == 0 || IsBusy) return false;

        var comanda = Selected;
        var lines = CartLines.ToList();
        var items = CartPayload(lines);
        var sent = false;

        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:comandas:addItems",
                new { comandaId = comanda.Id, items },
                ct => _api.AddComandaItemsAsync(comanda.Id, items, ct));

            sent = true;
            EmptyCart();
            await _print.PrintKitchenIfEnabledAsync(comanda.PrintTitle, KitchenLines(lines));
            await LoadCoreAsync();
            if (result.QueuedOffline) ErrorMessage = result.Message;
        });
        return sent;
    }

    [RelayCommand]
    private async Task RemoveOrderLineAsync(MesaOrderLine? line)
    {
        if (line == null || !line.CanRemove || Selected == null || !CanHandleMoney) return;
        if (!_dialogs.Confirm($"Remover 1× {line.Nome}?")) return;

        var comandaId = Selected.Id;
        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:comandas:removeOrderItem",
                new { comandaId, lineId = line.LineId, itemName = line.Nome },
                ct => _api.RemoveComandaOrderItemAsync(comandaId, line.LineId, line.Nome, ct));
            await LoadCoreAsync();
            if (result.QueuedOffline) ErrorMessage = result.Message;
        });
    }

    [RelayCommand]
    private async Task EditSentLineAsync(MesaOrderLine? line)
    {
        if (line == null || !line.CanEdit || Selected == null) return;
        var note = _dialogs.Prompt($"Observação para {line.Nome}:", "Editar item", line.Observacao ?? "");
        if (note == null) return;

        var comandaId = Selected.Id;
        var lineId = line.LineId!;
        var clean = string.IsNullOrWhiteSpace(note) ? null : note.Trim();
        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:comandas:setOrderItemNote",
                new { comandaId, lineId, note = clean },
                ct => _api.SetComandaOrderItemNoteAsync(comandaId, lineId, clean, ct));
            await ReloadOrdersCoreAsync();
            if (result.QueuedOffline) ErrorMessage = result.Message;
        });
    }

    /// <summary>Reimprime o item na cozinha (2ª via).</summary>
    [RelayCommand]
    private async Task PrintSentLineAsync(MesaOrderLine? line)
    {
        if (line == null || Selected == null) return;
        try
        {
            var result = await _print.PrintKitchenTicketAsync(
                $"{Selected.PrintTitle} (2ª via)",
                [new KitchenTicketLine(line.Nome, line.Quantidade, line.Note)],
                preview: true);
            if (result.Warning != null)
                _dialogs.Info(result.Warning, "Impressão");
        }
        catch (Exception ex)
        {
            ErrorMessage = GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message);
        }
    }

    [RelayCommand]
    private async Task CloseAsync()
    {
        if (Selected == null || !CanHandleMoney) return;

        if (CartLines.Count > 0)
        {
            switch (_dialogs.AskUnsentItems(
                        $"{Selected.Title} tem itens que ainda não foram para a cozinha.",
                        "Enviar e fechar", "Descartar e fechar", "Continuar na comanda"))
            {
                case UnsentChoice.Send:
                    if (!await SendCartCoreAsync()) return;
                    break;
                case UnsentChoice.Discard:
                    EmptyCart();
                    break;
                default:
                    return;
            }
        }

        if (Selected == null) return;
        var comanda = Selected;
        if (!_dialogs.Confirm($"Fechar a conta da {comanda.Title}?")) return;

        PdvConfig? config;
        try
        {
            config = await _api.GetConfigAsync();
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            config = new PdvConfig { PaymentMethods = _sync.GetCachedPaymentMethods() };
        }
        catch (Exception ex)
        {
            ErrorMessage = GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message);
            return;
        }

        var payment = _dialogs.PickPayment(config?.PaymentMethods ?? [], $"Pagamento — {comanda.Title}");
        if (payment == null) return;

        var comandaId = comanda.Id;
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
        var receiptLines = OrderLines
            .Select(l => new ConsumptionLine(l.Nome, l.Quantidade, l.UnitPrice, l.LineTotal))
            .ToList();
        var subtotal = receiptLines.Sum(l => l.LineTotal);
        if (subtotal <= 0) subtotal = comanda.Total;

        var closed = false;
        var queuedOffline = false;
        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:comandas:close",
                paymentPayload,
                ct => _api.CloseComandaAsync(comandaId, paymentPayload, ct));
            closed = true;
            queuedOffline = result.QueuedOffline;
            SelectSilently(null);
            await LoadCoreAsync();
            if (result.QueuedOffline) ErrorMessage = result.Message;
        });

        if (!closed) return;
        var fee = payment.ServiceFee;
        var discount = payment.Discount;
        AskAndPrintClosedComanda(new ConsumptionReceipt
        {
            StoreName = string.IsNullOrWhiteSpace(_branding.AppName) ? "GrillFlow" : _branding.AppName,
            Label = comanda.TableNumber is int table
                ? $"Comanda {comanda.ComandaNumber} - Mesa {table}"
                : $"Comanda {comanda.ComandaNumber}",
            CustomerName = string.IsNullOrWhiteSpace(comanda.CustomerName) ? null : comanda.CustomerName!.Trim(),
            ClosedAt = DateTime.Now,
            GuestCount = 1,
            Lines = receiptLines,
            Subtotal = subtotal,
            ServiceFee = fee,
            Discount = discount,
            Total = Math.Max(0m, subtotal + fee - discount),
            PaymentMethodName = payment.PaymentMethodName,
            OfflinePending = queuedOffline,
        }, comanda.ComandaNumber);
    }

    /// <summary>"Comanda fechada! Deseja imprimir?" — respeita a escolha salva em <c>PrintOrderOnClose</c>.</summary>
    private void AskAndPrintClosedComanda(ConsumptionReceipt receipt, int number)
    {
        var settings = _printSettings.Settings;
        var print = settings.PrintOrderOnClose;
        // "Imprimir sempre" é automático; a prévia só aparece quando o operador respondeu à pergunta.
        var asked = print == null;
        if (asked)
        {
            var choice = _dialogs.AskPrintOrder("Comanda Fechada!", $"Comanda: {number}");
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
            _print.PrintConsumptionReceipt(receipt, preview: asked);
        }
        catch (Exception ex)
        {
            GrillFlow.Core.Logging.AppLog.Warn("Comandas", "Falha ao imprimir a comanda fechada", ex);
            _dialogs.Info($"Comanda fechada, mas não foi impressa ({ex.Message}).", "Impressão");
        }
    }
}
