using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using GrillFlow.Offline;

namespace GrillFlow.App.ViewModels;

public enum DeliveryTab
{
    Delivery,
    Balcao,
    Ficha,
    Cancelados,
}

/// <summary>Quadro de pedidos em colunas (Cozinha → Aguardando → Saída → Entregue).</summary>
public sealed partial class DeliveryViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly SyncEngineAdapter _sync;
    private readonly IDialogService _dialogs;
    private readonly CaixaStateService _caixa;

    private List<DeliveryOrder> _board = [];      // ativos + entregues do dia
    private List<DeliveryOrder> _cancelled = [];  // cancelados do dia
    private bool _loadingBoard;

    public ObservableCollection<DeliveryColumnViewModel> Columns { get; } = new();

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsDeliveryTab), nameof(IsBalcaoTab), nameof(IsFichaTab), nameof(IsCanceladosTab))]
    private DeliveryTab selectedTab = DeliveryTab.Delivery;

    /// <summary>Campo do topo: telefone ou nome do cliente; ENTER abre o pedido.</summary>
    [ObservableProperty]
    private string customerQuery = "";

    /// <summary>A última busca não achou ninguém: o próximo ENTER abre o cadastro.</summary>
    [ObservableProperty]
    private bool noCustomerFound;

    partial void OnCustomerQueryChanged(string value) => NoCustomerFound = false;

    /// <summary>Filtra o quadro por número, cliente, endereço ou telefone.</summary>
    [ObservableProperty]
    private string boardSearch = "";

    [ObservableProperty]
    private string? notice;

    [ObservableProperty]
    private int selectedCount;

    public bool IsDeliveryTab => SelectedTab == DeliveryTab.Delivery;
    public bool IsBalcaoTab => SelectedTab == DeliveryTab.Balcao;
    public bool IsFichaTab => SelectedTab == DeliveryTab.Ficha;
    public bool IsCanceladosTab => SelectedTab == DeliveryTab.Cancelados;
    public bool HasSelection => SelectedCount > 0;
    public bool HasNotice => !string.IsNullOrWhiteSpace(Notice);

    public DeliveryViewModel(GrillApiService api, SyncEngineAdapter sync, IDialogService dialogs, CaixaStateService caixa)
    {
        _api = api;
        _sync = sync;
        _dialogs = dialogs;
        _caixa = caixa;
        Rebuild();
    }

    partial void OnSelectedCountChanged(int value) => OnPropertyChanged(nameof(HasSelection));

    partial void OnNoticeChanged(string? value) => OnPropertyChanged(nameof(HasNotice));

    partial void OnBoardSearchChanged(string value) => Rebuild();

    partial void OnSelectedTabChanged(DeliveryTab value)
    {
        Rebuild();
        if (value == DeliveryTab.Cancelados) _ = LoadCommand.ExecuteAsync(null);
    }

    [RelayCommand]
    private void SelectTab(string? tab)
    {
        if (Enum.TryParse<DeliveryTab>(tab, ignoreCase: true, out var parsed))
            SelectedTab = parsed;
    }

    // ───────────── carga ─────────────

    [RelayCommand]
    private async Task LoadAsync()
    {
        // O timer de atualização e o botão não devem empilhar chamadas.
        if (_loadingBoard) return;
        _loadingBoard = true;
        try
        {
            await RunBusyAsync(LoadCoreAsync);
        }
        finally
        {
            _loadingBoard = false;
        }
    }

    private async Task LoadCoreAsync()
    {
        Notice = null;
        try
        {
            var active = await _api.GetDeliveriesAsync(scope: "ativos");
            var delivered = await _api.GetDeliveriesAsync(scope: "entregues");
            _board = [.. active, .. delivered];

            _cancelled = SelectedTab == DeliveryTab.Cancelados
                ? await _api.GetDeliveriesAsync(scope: "cancelados")
                : _cancelled;
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            // O cache do sync só guarda pedidos ativos: entregues e cancelados ficam indisponíveis offline.
            _board = _sync.GetCachedDeliveries();
            _cancelled = [];
            Notice = "Sem conexão — mostrando o último sync. Entregues e cancelados ficam indisponíveis offline.";
        }

        Rebuild();
    }

    private void Rebuild()
    {
        var selected = Columns.SelectMany(c => c.Orders).Where(o => o.IsSelected).Select(o => o.Id).ToHashSet();
        var now = DateTimeOffset.Now;
        var search = BoardSearch;

        IEnumerable<DeliveryCardViewModel> Cards(IEnumerable<DeliveryOrder> source) => source
            .Where(o => o.Matches(search))
            .OrderBy(o => o.CreatedAt ?? 0)
            .Select(o => new DeliveryCardViewModel(o, now) { IsSelected = selected.Contains(o.Id) });

        Columns.Clear();

        if (SelectedTab == DeliveryTab.Cancelados)
        {
            var column = new DeliveryColumnViewModel("Cancelados", "#FFE53935", null);
            column.SetCards(Cards(_cancelled));
            Hook(column);
            Columns.Add(column);
        }
        else
        {
            var kind = SelectedTab switch
            {
                DeliveryTab.Balcao => DeliveryKind.Balcao,
                DeliveryTab.Ficha => DeliveryKind.Ficha,
                _ => DeliveryKind.Delivery,
            };
            var ofKind = _board.Where(o => o.Kind == kind && !string.Equals(o.StatusKey, DeliveryStatus.Cancelado)).ToList();

            foreach (var (col, accent) in new[]
                     {
                         (DeliveryColumn.Cozinha, "#FFFFA000"),
                         (DeliveryColumn.AguardandoEntrega, "#FFFFB300"),
                         (DeliveryColumn.SaidaParaEntrega, "#FFC6D200"),
                         (DeliveryColumn.Entregue, "#FF4CAF50"),
                     })
            {
                // Balcão e ficha não saem para entrega: a coluna só faz sentido para delivery.
                if (col == DeliveryColumn.SaidaParaEntrega && kind != DeliveryKind.Delivery) continue;

                var column = new DeliveryColumnViewModel(DeliveryStatus.ColumnTitle(col), accent, col);
                column.SetCards(Cards(ofKind.Where(o => o.Column == col)));
                Hook(column);
                Columns.Add(column);
            }
        }

        RefreshSelectedCount();
    }

    private void Hook(DeliveryColumnViewModel column)
    {
        foreach (var card in column.Orders)
            card.PropertyChanged += (_, e) =>
            {
                if (e.PropertyName == nameof(DeliveryCardViewModel.IsSelected)) RefreshSelectedCount();
            };
        column.PropertyChanged += (_, e) =>
        {
            if (e.PropertyName == nameof(DeliveryColumnViewModel.IsAllSelected)) RefreshSelectedCount();
        };
    }

    private void RefreshSelectedCount() =>
        SelectedCount = Columns.SelectMany(c => c.Orders).Count(o => o.IsSelected);

    [RelayCommand]
    private void ClearSelection()
    {
        foreach (var card in Columns.SelectMany(c => c.Orders)) card.IsSelected = false;
    }

    // ───────────── novo pedido ─────────────

    [RelayCommand]
    private async Task SearchCustomerAsync()
    {
        var query = CustomerQuery?.Trim() ?? "";
        if (query.Length == 0) return;

        // Segundo ENTER depois de "nenhum cliente encontrado": cadastra.
        if (NoCustomerFound)
        {
            await RegisterCustomerAsync();
            return;
        }

        List<Customer> found;
        try
        {
            found = await _api.SearchCustomersAsync(query);
        }
        catch (Exception ex)
        {
            // Sem rede ou servidor desatualizado: não derruba o app; o botão NOVO CLIENTE continua disponível.
            GrillFlow.Core.Logging.AppLog.Warn("Delivery", "Busca de cliente falhou", ex);
            Notice = NetworkErrors.IsTransient(ex)
                ? "Sem conexão — não foi possível buscar o cliente."
                : "Não foi possível buscar o cliente agora.";
            return;
        }

        Notice = null;
        if (found.Count == 0)
        {
            NoCustomerFound = true;
            return;
        }

        var customer = found.Count == 1 ? found[0] : _dialogs.PickCustomer(found);
        if (customer == null) return;

        if (await OpenEditorAsync(DeliveryKind.Delivery, customer))
            CustomerQuery = "";
    }

    /// <summary>Botão NOVO CLIENTE (ou ENTER após a busca vazia): cadastra e segue para o pedido.</summary>
    [RelayCommand]
    private async Task RegisterCustomerAsync()
    {
        var query = CustomerQuery?.Trim() ?? "";
        var isPhone = query.Any(char.IsDigit) && query.All(c => char.IsDigit(c) || " ()-+".Contains(c));

        var draft = _dialogs.EditCustomer(isPhone ? null : query, isPhone ? query : null);
        if (draft == null) return;

        Customer? created = null;
        await RunBusyAsync(async () =>
        {
            await _api.CreateCustomerAsync(draft.ToPayload());

            // O servidor devolve só o id interno; recarrega pelo telefone para pedir com o id certo.
            try
            {
                created = (await _api.SearchCustomersAsync(draft.Phone))
                    .FirstOrDefault(c => c.Name.Equals(draft.Name, StringComparison.OrdinalIgnoreCase));
            }
            catch (Exception ex)
            {
                GrillFlow.Core.Logging.AppLog.Warn("Delivery", "Cliente criado, mas a releitura falhou", ex);
            }

            created ??= new Customer { Name = draft.Name, Phone = draft.Phone, Address = draft.ComposeAddress() };
        });

        // Falha ao cadastrar: RunBusyAsync já mostrou o erro e o campo de busca fica como estava.
        if (created == null) return;

        NoCustomerFound = false;
        Notice = "Cliente cadastrado.";
        if (await OpenEditorAsync(DeliveryKind.Delivery, created))
            CustomerQuery = "";
    }

    [RelayCommand]
    private async Task NewCounterSaleAsync() => await OpenEditorAsync(DeliveryKind.Balcao);

    [RelayCommand]
    private async Task NewOrderAsync()
    {
        var kind = SelectedTab switch
        {
            DeliveryTab.Balcao => DeliveryKind.Balcao,
            DeliveryTab.Ficha => DeliveryKind.Ficha,
            _ => DeliveryKind.Delivery,
        };
        await OpenEditorAsync(kind);
    }

    /// <summary>Abre o editor e envia o pedido. Devolve true se um pedido foi criado.</summary>
    private async Task<bool> OpenEditorAsync(
        DeliveryKind kind, Customer? customer = null, string? prefillName = null, string? prefillPhone = null)
    {
        if (!await EnsureCaixaOpenAsync("criar pedidos")) return false;

        IReadOnlyList<MenuItem> menu;
        IReadOnlyList<Comanda> comandas;
        try
        {
            menu = await _sync.GetMenuItemsAsync();
            comandas = await _api.GetComandasAsync();
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            menu = await _sync.GetMenuItemsAsync();
            comandas = _sync.GetCachedComandas();
        }

        var request = _dialogs.EditDeliveryOrder(
            new DeliveryEditorContext(kind, menu, comandas, customer, prefillName, prefillPhone));
        if (request == null) return false;

        var created = false;
        await RunBusyAsync(async () =>
        {
            var payload = DeliveryPayloads.Create(request);
            var result = await _sync.MutateAsync(
                "grill:delivery:create",
                payload,
                ct => _api.CreateDeliveryAsync(payload, ct));
            if (result.QueuedOffline) Notice = result.Message;
            created = true;
        });

        if (created)
        {
            // Mostra o pedido novo na aba do tipo certo.
            SelectedTab = request.Kind switch
            {
                DeliveryKind.Balcao => DeliveryTab.Balcao,
                DeliveryKind.Ficha => DeliveryTab.Ficha,
                _ => DeliveryTab.Delivery,
            };
            await LoadAsync();
        }

        return created;
    }

    // ───────────── avançar / cancelar ─────────────

    [RelayCommand]
    private async Task AdvanceAsync(DeliveryCardViewModel? card)
    {
        if (card is { HasNext: true }) await AdvanceCardsAsync([card]);
    }

    [RelayCommand]
    private async Task AdvanceSelectedAsync()
    {
        var cards = Columns.SelectMany(c => c.Orders).Where(o => o.IsSelected && o.HasNext).ToList();
        if (cards.Count == 0)
        {
            Notice = "Nenhum dos pedidos marcados pode avançar.";
            return;
        }

        await AdvanceCardsAsync(cards);
    }

    private async Task AdvanceCardsAsync(IReadOnlyList<DeliveryCardViewModel> cards)
    {
        var needsPayment = cards.Any(c => DeliveryStatus.RequiresPayment(c.NextStatus));
        var needsDriver = cards.Any(c => c.NextStatus == DeliveryStatus.Saiu);

        DeliveryPaymentInput? payment = null;
        if (needsPayment)
        {
            // Entregar gera venda e movimento de caixa: o servidor recusa com o caixa fechado.
            if (!await EnsureCaixaOpenAsync("confirmar entregas")) return;

            PdvConfig? config = null;
            try
            {
                config = await _api.GetConfigAsync();
            }
            catch (Exception ex) when (NetworkErrors.IsTransient(ex))
            {
                // sem rede: PickPayment oferece as formas padrão
            }

            var title = cards.Count == 1 ? $"Pagamento — Pedido {cards[0].Number}" : $"Pagamento — {cards.Count} pedidos";
            var pick = _dialogs.PickPayment(config?.PaymentMethods ?? [], title);
            if (pick == null) return;
            payment = new DeliveryPaymentInput(pick.PaymentMethodId, pick.PaymentMethodName, pick.PaymentType);
        }

        string? driver = null;
        if (needsDriver)
        {
            var current = cards.Select(c => c.DriverName).FirstOrDefault(d => d.Length > 0) ?? "";
            driver = _dialogs.Prompt("Nome do entregador (opcional):", "Saída para entrega", current);
            if (driver == null) return;
        }

        var failures = new List<string>();
        await RunBusyAsync(async () =>
        {
            foreach (var card in cards)
            {
                var next = card.NextStatus!;
                var id = card.Id;
                var pay = DeliveryStatus.RequiresPayment(next) ? payment : null;
                var drv = next == DeliveryStatus.Saiu ? driver : null;
                try
                {
                    var result = await _sync.MutateAsync(
                        "grill:delivery:updateStatus",
                        DeliveryPayloads.UpdateStatus(id, next, pay, drv),
                        ct => _api.UpdateDeliveryStatusAsync(DeliveryPayloads.UpdateStatus(id, next, pay, drv), ct));
                    if (result.QueuedOffline) Notice = result.Message;
                }
                catch (Exception ex)
                {
                    failures.Add($"{card.Number}: {GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message)}");
                }
            }
        });

        if (failures.Count > 0)
            _dialogs.Info("Alguns pedidos não foram atualizados:\n\n" + string.Join("\n", failures), "Delivery");

        ClearSelection();
        await LoadAsync();
    }

    [RelayCommand]
    private async Task CancelAsync(DeliveryCardViewModel? card)
    {
        if (card is not { CanCancel: true }) return;
        if (!_dialogs.Confirm($"Cancelar o pedido {card.Number} ({card.Title})?")) return;

        var id = card.Id;
        await RunBusyAsync(async () =>
        {
            var payload = DeliveryPayloads.UpdateStatus(id, DeliveryStatus.Cancelado);
            var result = await _sync.MutateAsync(
                "grill:delivery:updateStatus",
                payload,
                ct => _api.UpdateDeliveryStatusAsync(payload, ct));
            if (result.QueuedOffline) Notice = result.Message;
        });

        await LoadAsync();
    }

    /// <summary>Confere o caixa (atualizando do servidor se ainda não foi carregado) e avisa se estiver fechado.</summary>
    private async Task<bool> EnsureCaixaOpenAsync(string action)
    {
        if (!_caixa.IsLoaded)
        {
            try
            {
                await _caixa.RefreshAsync();
            }
            catch
            {
                // sem resposta: deixa o servidor decidir
                return true;
            }
        }

        if (_caixa.IsOpen) return true;

        _dialogs.Info($"Abra o caixa para {action}.\n\nUse o botão ABRIR CAIXA no topo da tela.", "Caixa fechado");
        return false;
    }
}
