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

public enum DeliverySection
{
    Pedidos,
    Clientes,
    Entregadores,
}

/// <summary>Entregador com os pedidos que ainda estão na rua (ou aguardando saída).</summary>
public sealed record DriverSummary(string Name, int Count, string TotalText, IReadOnlyList<string> Lines);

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
    private readonly AuthService _auth;
    private readonly INavigationService _nav;
    private readonly PrintService _print;
    private readonly PrinterSettingsService _printSettings;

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

    /// <summary>Clientes achados na última busca (cartões que substituem o quadro).</summary>
    public ObservableCollection<CustomerCardViewModel> CustomerResults { get; } = new();

    [ObservableProperty]
    private bool isSearching;

    /// <summary>Tela de lançamento de pedido (ocupa a área do Delivery enquanto está aberta).</summary>
    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsOrdering))]
    private OrderScreenViewModel? order;

    public bool IsOrdering => Order != null;

    /// <summary>O quadro só aparece quando não há resultado de busca nem aviso de "cliente não encontrado".</summary>
    public bool ShowBoard => Section == DeliverySection.Pedidos && !IsSearching && !NoCustomerFound;

    /// <summary>Seção da faixa lateral: quadro de pedidos, busca de clientes ou entregadores.</summary>
    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsPedidosSection), nameof(IsClientesSection), nameof(IsEntregadoresSection), nameof(ShowBoard))]
    private DeliverySection section = DeliverySection.Pedidos;

    public bool IsPedidosSection => Section == DeliverySection.Pedidos;
    public bool IsClientesSection => Section == DeliverySection.Clientes;
    public bool IsEntregadoresSection => Section == DeliverySection.Entregadores;

    public ObservableCollection<DriverSummary> Drivers { get; } = new();
    public bool HasNoDrivers => Drivers.Count == 0;

    /// <summary>Evento para a view levar o foco ao campo de busca de cliente.</summary>
    public event Action? FocusCustomerSearchRequested;

    [RelayCommand]
    private void SelectSection(string? name)
    {
        if (!Enum.TryParse<DeliverySection>(name, ignoreCase: true, out var parsed)) return;
        Section = parsed;
        if (parsed == DeliverySection.Clientes) FocusCustomerSearchRequested?.Invoke();
    }

    private void RebuildDrivers()
    {
        var onRoad = _board
            .Where(o => o.Kind == DeliveryKind.Delivery && o.Column is DeliveryColumn.AguardandoEntrega or DeliveryColumn.SaidaParaEntrega)
            .GroupBy(o => string.IsNullOrWhiteSpace(o.DriverName) ? "Sem entregador" : o.DriverName!.Trim())
            .OrderBy(g => g.Key == "Sem entregador" ? 1 : 0).ThenBy(g => g.Key, StringComparer.CurrentCultureIgnoreCase);

        Drivers.Clear();
        foreach (var g in onRoad)
        {
            var total = g.Sum(o => o.EffectiveTotal);
            var lines = g.Select(o => $"{o.DisplayNumber} · {(string.IsNullOrWhiteSpace(o.CustomerName) ? "Sem nome" : o.CustomerName)}" +
                                      (string.IsNullOrWhiteSpace(o.Address) ? "" : $" — {o.Address}")).ToList();
            Drivers.Add(new DriverSummary(g.Key, g.Count(), total.ToString("C", System.Globalization.CultureInfo.GetCultureInfo("pt-BR")), lines));
        }

        OnPropertyChanged(nameof(HasNoDrivers));
    }

    partial void OnIsSearchingChanged(bool value) => OnPropertyChanged(nameof(ShowBoard));

    partial void OnNoCustomerFoundChanged(bool value) => OnPropertyChanged(nameof(ShowBoard));

    partial void OnCustomerQueryChanged(string value)
    {
        NoCustomerFound = false;
        if (string.IsNullOrWhiteSpace(value)) CloseSearch();
    }

    private void CloseSearch()
    {
        IsSearching = false;
        CustomerResults.Clear();
    }

    /// <summary>X do campo de busca: limpa o texto e volta ao quadro.</summary>
    [RelayCommand]
    private void ClearSearch() => CustomerQuery = "";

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

    public DeliveryViewModel(GrillApiService api, SyncEngineAdapter sync, IDialogService dialogs, CaixaStateService caixa, AuthService auth, INavigationService nav, PrintService print, PrinterSettingsService printSettings)
    {
        _print = print;
        _printSettings = printSettings;
        _auth = auth;
        _nav = nav;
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
            if (_sync.PendingCount > 0)
            {
                _board = _sync.GetCachedDeliveries();
                _cancelled = [];
                Notice = "Há operações não enviadas — mostrando o que está neste computador.";
                Rebuild();
                return;
            }

            var active = await _sync.ReadThroughAsync(
                async ct => (await _api.GetDeliveriesAsync(scope: "ativos", ct: ct)).ToList(),
                snap => snap.Delivery,
                (snap, list) => snap.Delivery = list);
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

        RebuildDrivers();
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

        CustomerResults.Clear();
        foreach (var customer in found) CustomerResults.Add(new CustomerCardViewModel(customer));
        IsSearching = true;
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
            var id = await _api.CreateCustomerAsync(draft.ToPayload());
            created = new Customer { Id = id ?? "", Name = draft.Name, Phone = draft.Phone };
            new CustomerCardViewModel(created).Apply(draft);
        });

        // Falha ao cadastrar: RunBusyAsync já mostrou o erro e o campo de busca fica como estava.
        if (created == null) return;

        NoCustomerFound = false;
        Notice = "Cliente cadastrado.";
        if (await OpenEditorAsync(DeliveryKind.Delivery, created, address: created.AllAddresses.FirstOrDefault()))
            CustomerQuery = "";
    }

    // ───────────── ações do cartão de cliente ─────────────

    /// <summary>Clicar num endereço do cartão: abre o pedido de delivery já com ele.</summary>
    [RelayCommand]
    private async Task OrderForAddressAsync(AddressOptionViewModel? option)
    {
        if (option == null) return;
        if (await OpenEditorAsync(DeliveryKind.Delivery, option.Card.Customer, address: option.Address))
            CustomerQuery = "";
    }

    [RelayCommand]
    private async Task CounterSaleForAsync(CustomerCardViewModel? card)
    {
        if (card == null) return;
        if (await OpenEditorAsync(DeliveryKind.Balcao, card.Customer))
            CustomerQuery = "";
    }

    [RelayCommand]
    private async Task EditCustomerAsync(CustomerCardViewModel? card)
    {
        if (card == null) return;
        var draft = _dialogs.EditCustomer(null, null, CustomerDraft.FromCustomer(card.Customer));
        if (draft != null) await SaveCustomerAsync(card, draft, "Cliente atualizado.");
    }

    [RelayCommand]
    private async Task AddAddressAsync(CustomerCardViewModel? card)
    {
        if (card == null) return;
        var address = _dialogs.EditAddress(card.Name);
        if (address == null) return;
        await SaveCustomerAsync(card, CustomerDraft.FromCustomer(card.Customer).WithAddress(address), "Endereço adicionado.");
    }

    [RelayCommand]
    private async Task RemoveAddressAsync(AddressOptionViewModel? option)
    {
        if (option == null) return;
        if (!_dialogs.Confirm($"Remover o endereço?\n\n{option.Text}", "Remover endereço")) return;

        var draft = CustomerDraft.FromCustomer(option.Card.Customer);
        var index = option.Card.Addresses.IndexOf(option);
        if (index < 0) return;
        await SaveCustomerAsync(option.Card, draft.WithoutAddress(index), "Endereço removido.");
    }

    /// <summary>Grava o cliente no servidor (precisa de internet) e só então atualiza o cartão.</summary>
    private async Task SaveCustomerAsync(CustomerCardViewModel card, CustomerDraft draft, string successNotice)
    {
        var error = draft.Validate(requireAddress: false);
        if (error != null)
        {
            ErrorMessage = error;
            return;
        }

        if (string.IsNullOrWhiteSpace(card.Customer.Id))
        {
            ErrorMessage = "Cliente sem identificação no servidor; busque de novo para editar.";
            return;
        }

        await RunBusyAsync(async () =>
        {
            await _api.UpdateCustomerAsync(draft.ToPayload(card.Customer.Id));
            card.Apply(draft);
            Notice = successNotice;
        });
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
        DeliveryKind kind, Customer? customer = null, string? prefillName = null, string? prefillPhone = null,
        CustomerAddress? address = null)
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

        PdvConfig? config = null;
        try
        {
            config = await _api.GetConfigAsync();
        }
        catch (Exception ex)
        {
            config = new PdvConfig { PaymentMethods = _sync.GetCachedPaymentMethods() };
            // Sem rede (ou config indisponível): a tela oferece as formas de pagamento padrão.
            GrillFlow.Core.Logging.AppLog.Warn("Delivery", "Formas de pagamento indisponíveis", ex);
        }

        IReadOnlyList<DeliveryArea> areas = [];
        try
        {
            areas = await _api.GetDeliveryAreasAsync();
        }
        catch (Exception ex)
        {
            // Sem rede ou servidor antigo: a taxa de entrega fica manual.
            GrillFlow.Core.Logging.AppLog.Warn("Delivery", "Áreas de entrega indisponíveis", ex);
        }

        IReadOnlyList<MenuCategory> categories = [];
        try
        {
            categories = await _api.GetMenuCategoriesAsync();
        }
        catch (Exception ex)
        {
            // Sem rede: categorias em ordem alfabética, ainda com Espetinhos primeiro.
            GrillFlow.Core.Logging.AppLog.Warn("Delivery", "Ordem das categorias indisponível", ex);
        }

        var screen = new OrderScreenViewModel(
            new DeliveryEditorContext(
                kind, menu, comandas, customer, prefillName, prefillPhone, address,
                config?.PaymentMethods, GetOperatorName(), areas, categories),
            pickOptions: item => _dialogs.PickItemOptions(item),
            loadHistory: async (id, phone) => await _api.GetCustomerOrdersAsync(id, phone),
            validateCoupon: (code, subtotal) => _api.ValidateCouponAsync(code, subtotal),
            channels: new OrderChannelGateway(
                Load: async () => await _api.GetSalesChannelsAsync(),
                Create: name => _api.CreateSalesChannelAsync(name),
                Rename: (id, name) => _api.RenameSalesChannelAsync(id, name),
                Remove: id => _api.RemoveSalesChannelAsync(id),
                Prompt: (message, title, initial) => _dialogs.Prompt(message, title, initial),
                Confirm: message => _dialogs.Confirm(message, "Remover canal")));

        var created = false;
        DeliveryCreateRequest? request = null;
        Order = screen;
        try
        {
            // A tela fica aberta até criar o pedido ou o operador voltar; se o envio falhar, o erro
            // aparece nela e os itens continuam lá.
            while (true)
            {
                var done = new TaskCompletionSource<DeliveryCreateRequest?>();
                void OnCompleted(DeliveryCreateRequest? r) => done.TrySetResult(r);
                screen.Completed += OnCompleted;
                var submitted = await done.Task;
                screen.Completed -= OnCompleted;

                if (submitted == null) return false;

                screen.IsSubmitting = true;
                try
                {
                    var payload = DeliveryPayloads.Create(submitted);
                    // Id próprio: permite avançar o pedido antes de ele sincronizar.
                    if (payload is Dictionary<string, object?> fields) fields["localOrderId"] = Guid.NewGuid().ToString();
                    var result = await _sync.MutateAsync(
                        "grill:delivery:create",
                        payload,
                        ct => _api.CreateDeliveryAsync(payload, ct));
                    if (result.QueuedOffline) Notice = result.Message;
                    request = submitted;
                    created = true;
                    break;
                }
                catch (Exception ex)
                {
                    GrillFlow.Core.Logging.AppLog.Warn("Delivery", "Falha ao criar pedido", ex);
                    screen.ErrorMessage = GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message);
                }
                finally
                {
                    screen.IsSubmitting = false;
                }
            }
        }
        finally
        {
            Order = null;
        }

        if (created && request != null)
        {
            // Mostra o pedido novo na aba do tipo certo.
            SelectedTab = request.Kind switch
            {
                DeliveryKind.Balcao => DeliveryTab.Balcao,
                DeliveryKind.Ficha => DeliveryTab.Ficha,
                _ => DeliveryTab.Delivery,
            };
            await PrintKitchenForOrderAsync(request);
            await LoadAsync();
            AskAndPrintCreatedOrder(request);
        }

        return created;
    }

    /// <summary>Comanda de cozinha do balcão / ficha / delivery lançado neste PC.</summary>
    private Task PrintKitchenForOrderAsync(DeliveryCreateRequest request)
    {
        var kind = request.Kind switch
        {
            DeliveryKind.Balcao => "Balcão",
            DeliveryKind.Ficha => "Ficha",
            _ => "Entrega",
        };
        var header = string.IsNullOrWhiteSpace(request.CustomerName) ? kind : $"{kind} - {request.CustomerName.Trim()}";
        var lines = request.Items
            .Select(i => new KitchenTicketLine(i.Nome, i.Qtd, MenuOptionRules.KitchenNote(i.Opcoes, i.Observacao)))
            .ToList();
        return _print.PrintKitchenIfEnabledAsync(header, lines);
    }

    /// <summary>"Venda registrada! Deseja imprimir?" — respeita a escolha salva em <c>PrintOrderOnClose</c>.</summary>
    private void AskAndPrintCreatedOrder(DeliveryCreateRequest request)
    {
        var settings = _printSettings.Settings;
        var print = settings.PrintOrderOnClose;
        // "Imprimir sempre" é automático; a prévia só aparece quando o operador respondeu à pergunta.
        var asked = print == null;
        if (asked)
        {
            var choice = _dialogs.AskPrintOrder();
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
            var created = FindCreatedOrder(request) ?? BuildOrderFromRequest(request);
            var lines = DeliveryTicketFormatter.BuildLines(created, request.DriverName, DateTime.Now);
            _print.PrintDeliveryTicket(lines, created.DisplayNumber, preview: asked);
        }
        catch (Exception ex)
        {
            GrillFlow.Core.Logging.AppLog.Warn("Delivery", "Falha ao imprimir o pedido recém-criado", ex);
            _dialogs.Info($"Pedido registrado, mas não foi impresso ({ex.Message}).", "Impressão");
        }
    }

    /// <summary>O pedido recém-criado é o de maior número do mesmo tipo no quadro já recarregado.</summary>
    private DeliveryOrder? FindCreatedOrder(DeliveryCreateRequest request) =>
        _board
            .Where(o => o.Kind == request.Kind && o.OrderNumber is > 0)
            .OrderByDescending(o => o.OrderNumber)
            .FirstOrDefault();

    /// <summary>Sem número oficial (pedido na fila offline): imprime com o que o operador lançou.</summary>
    private static DeliveryOrder BuildOrderFromRequest(DeliveryCreateRequest r) => new()
    {
        CustomerName = r.CustomerName ?? "",
        CustomerPhone = r.CustomerPhone,
        Address = r.Address,
        OrderType = r.Kind switch
        {
            DeliveryKind.Balcao => "balcao",
            DeliveryKind.Ficha => "ficha",
            _ => "delivery",
        },
        Subtotal = r.Subtotal,
        DeliveryFee = r.Kind == DeliveryKind.Delivery ? r.DeliveryFee : 0m,
        Surcharge = r.Surcharge,
        Discount = r.Discount,
        Total = r.Total,
        DeliveryNotes = r.DeliveryNotes,
        PaymentMethodName = r.Payment?.PaymentMethodName,
        ChangeFor = r.ChangeFor,
        SalesChannelName = r.SalesChannelName,
        Items = System.Text.Json.JsonSerializer.SerializeToElement(
            r.Items.Select(i => new { nome = i.Nome, preco = i.Preco, qtd = i.Qtd, observacao = i.Observacao, opcoes = i.Opcoes })),
    };

    private string? GetOperatorName() =>
        GrillAccess.FormatDisplayName(
            _auth.Session.Context?.User?.Username ?? _auth.Session.User?.Email,
            _auth.Session.User?.Email ?? _auth.Session.Context?.User?.Email);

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
        // Pedido com forma de pagamento já escolhida no lançamento não pergunta de novo (o servidor usa a gravada).
        var needsPayment = cards.Any(c => DeliveryStatus.RequiresPayment(c.NextStatus) && !c.Order.HasChosenPayment);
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
                config = new PdvConfig { PaymentMethods = _sync.GetCachedPaymentMethods() };
            }

            var unpaid = cards.Where(c => !c.Order.HasChosenPayment).ToList();
            var title = unpaid.Count == 1 ? $"Pagamento — Pedido {unpaid[0].Number}" : $"Pagamento — {unpaid.Count} pedidos";
            var pick = _dialogs.PickPayment(config?.PaymentMethods ?? [], title);
            if (pick == null) return;
            payment = new DeliveryPaymentInput(pick.PaymentMethodId, pick.PaymentMethodName, pick.PaymentType);
        }

        string? driver = null;
        var printTicket = false;
        if (needsDriver)
        {
            var current = cards.Select(c => c.DriverName).FirstOrDefault(d => d.Length > 0) ?? "";
            List<Driver>? drivers = null;
            try
            {
                drivers = await _api.GetDriversAsync();
            }
            catch (Exception ex) when (NetworkErrors.IsTransient(ex))
            {
                // sem rede: cai no nome digitado, como antes
            }

            if (drivers == null)
            {
                driver = _dialogs.Prompt("Nome do entregador (opcional):", "Saída para entrega", current);
                if (driver == null) return;
            }
            else
            {
                var pick = _dialogs.PickDriver(drivers, current);
                if (pick == null) return;
                driver = pick.Name;
                printTicket = pick.Print;
                if (pick.IsNew)
                {
                    try
                    {
                        await _api.CreateDriverAsync(pick.Name);
                    }
                    catch (Exception ex)
                    {
                        // a saída segue com o nome digitado; só não fica cadastrado
                        GrillFlow.Core.Logging.AppLog.Warn("Delivery", "Não cadastrou o entregador novo", ex);
                    }
                }
            }
        }

        var failures = new List<string>();
        var departed = new List<DeliveryCardViewModel>();
        await RunBusyAsync(async () =>
        {
            foreach (var card in cards)
            {
                var next = card.NextStatus!;
                var id = card.Id;
                var pay = DeliveryStatus.RequiresPayment(next) && !card.Order.HasChosenPayment ? payment : null;
                var drv = next == DeliveryStatus.Saiu ? driver : null;
                try
                {
                    var result = await _sync.MutateAsync(
                        "grill:delivery:updateStatus",
                        DeliveryPayloads.UpdateStatus(id, next, pay, drv),
                        ct => _api.UpdateDeliveryStatusAsync(DeliveryPayloads.UpdateStatus(id, next, pay, drv), ct));
                    if (result.QueuedOffline) Notice = result.Message;
                    if (next == DeliveryStatus.Saiu) departed.Add(card);
                }
                catch (Exception ex)
                {
                    failures.Add($"{card.Number}: {GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message)}");
                }
            }
        });

        if (printTicket)
        {
            foreach (var card in departed)
            {
                try
                {
                    var lines = DeliveryTicketFormatter.BuildLines(card.Order, driver, DateTime.Now);
                    _print.PrintDeliveryTicket(lines, card.Number, preview: true);
                }
                catch (Exception ex)
                {
                    GrillFlow.Core.Logging.AppLog.Warn("Delivery", $"Falha ao imprimir comanda {card.Number}", ex);
                    failures.Add($"{card.Number}: saiu para entrega, mas a comanda não foi impressa ({ex.Message})");
                }
            }
        }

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
