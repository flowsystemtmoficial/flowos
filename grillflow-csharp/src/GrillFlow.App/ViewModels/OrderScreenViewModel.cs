using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Converters;
using GrillFlow.App.Services;
using GrillFlow.App.Views;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Dados com que a tela de novo pedido é aberta.</summary>
public sealed record DeliveryEditorContext(
    DeliveryKind Kind,
    IReadOnlyList<MenuItem> Menu,
    IReadOnlyList<Comanda> Comandas,
    Customer? Customer = null,
    string? PrefillName = null,
    string? PrefillPhone = null,
    CustomerAddress? Address = null,
    IReadOnlyList<PaymentMethod>? PaymentMethods = null,
    string? OperatorName = null,
    IReadOnlyList<DeliveryArea>? Areas = null,
    IReadOnlyList<MenuCategory>? Categories = null);

/// <summary>Acesso do pedido aos canais de venda do restaurante (servidor) e aos diálogos de texto.</summary>
public sealed record OrderChannelGateway(
    Func<Task<IReadOnlyList<SalesChannel>>> Load,
    Func<string, Task> Create,
    Func<string, string, Task> Rename,
    Func<string, Task> Remove,
    Func<string, string, string, string?> Prompt,
    Func<string, bool> Confirm);

public enum OrderStep
{
    Items,
    Payment,
}

public sealed partial class EditorLineViewModel : ObservableObject
{
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    public EditorLineViewModel(MenuItem item, string? note = null, IReadOnlyList<ChosenOption>? options = null)
    {
        MenuItemId = string.IsNullOrWhiteSpace(item.Id) ? null : item.Id;
        Nome = item.Nome;
        Options = options is { Count: > 0 } ? options : [];
        // Variação pode trocar o preço-base e adicionais somam: o servidor recebe o preço unitário final.
        Preco = MenuOptionRules.UnitPrice(item.Preco, Options);
        Note = string.IsNullOrWhiteSpace(note) ? null : note.Trim();
    }

    public string? MenuItemId { get; }
    public string Nome { get; }
    public decimal Preco { get; }

    /// <summary>Variações e adicionais escolhidos nesta linha.</summary>
    public IReadOnlyList<ChosenOption> Options { get; }

    public bool HasOptions => Options.Count > 0;

    /// <summary>"700ml, Morango, Banana" (mostrado sob o nome, na cozinha e no histórico).</summary>
    public string OptionsText => MenuOptionRules.Summary(Options);

    /// <summary>Chave da combinação de opções: só funde linhas idênticas.</summary>
    public string OptionsKey => MenuOptionRules.Key(Options);

    /// <summary>Observação do item (ex.: "sem cebola"); vai como <c>observacao</c> na linha do pedido.</summary>
    public string? Note { get; }

    public bool HasNote => Note != null;
    public string PriceText => Preco.ToString("C", Pt);
    public string LineTotalText => (Preco * Qtd).ToString("C", Pt);

    [ObservableProperty]
    private int qtd = 1;

    partial void OnQtdChanged(int value) => OnPropertyChanged(nameof(LineTotalText));
}

/// <summary>Tela de lançamento de pedido do Delivery: itens + cardápio e, depois, pagamento e entrega.</summary>
public sealed partial class OrderScreenViewModel : ObservableObject
{
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");
    private const string AllCategories = "Todos";

    private readonly IReadOnlyList<MenuItem> _menu;
    private readonly Func<MenuItem, ItemOptionsResult?>? _pickOptions;
    private readonly Func<string?, string?, Task<IReadOnlyList<DeliveryOrder>>>? _loadHistory;
    private readonly OrderChannelGateway? _channelGateway;
    private readonly string? _customerId;

    public OrderScreenViewModel(
        DeliveryEditorContext context,
        Func<MenuItem, ItemOptionsResult?>? pickOptions = null,
        Func<string?, string?, Task<IReadOnlyList<DeliveryOrder>>>? loadHistory = null,
        OrderChannelGateway? channels = null,
        Func<string, decimal, Task<Coupon>>? validateCoupon = null)
    {
        _pickOptions = pickOptions;
        _validateCoupon = validateCoupon;
        _loadHistory = loadHistory;
        _channelGateway = channels;
        _menu = context.Menu.Where(m => m.Ativo).OrderBy(m => m.Nome).ToList();
        foreach (var m in _menu) m.ImagemUrl = BrandingService.NormalizeMediaUrl(m.ImagemUrl);

        Comandas = context.Comandas.Where(c => c.IsOpen).OrderBy(c => c.ComandaNumber).ToList();
        PaymentMethods = context.PaymentMethods is { Count: > 0 } methods
            ? methods.Where(p => p.Active).ToList()
            : DefaultPaymentMethods();
        OperatorName = context.OperatorName ?? "";
        selectedKind = context.Kind;
        foreach (var area in (context.Areas ?? []).Where(a => a.Active).OrderBy(a => a.Name, StringComparer.CurrentCultureIgnoreCase))
            Areas.Add(area);

        if (context.Customer is { } c)
        {
            _customerId = string.IsNullOrWhiteSpace(c.Id) ? null : c.Id;
            customerName = c.Name;
            customerPhone = c.Phone ?? "";
            // Endereço escolhido no cartão do cliente; sem escolha, o primeiro cadastrado.
            address = (context.Address ?? c.AllAddresses.FirstOrDefault())?.Display ?? c.Address ?? "";
            // A observação fixa do cliente ("Muito molho!") vira a observação interna do pedido.
            notes = c.Notes?.Trim() ?? "";
        }
        else
        {
            customerName = context.PrefillName ?? "";
            customerPhone = context.PrefillPhone ?? "";
        }

        // Cliente com bairro cadastrado numa área de entrega: já entra com a taxa dela.
        var areaNeighborhood = (context.Address ?? context.Customer?.AllAddresses.FirstOrDefault())?.Neighborhood;
        if (DeliveryAreaRules.FindByNeighborhood(Areas, areaNeighborhood) is { } preselected)
        {
            selectedArea = preselected;
            deliveryFeeText = preselected.Fee.ToString("0.00", Pt);
        }

        Categories.Add(AllCategories);
        foreach (var category in CategoryOrder.Sort(
                     _menu.Select(m => m.Categoria?.Trim() ?? "")
                         .Where(x => x.Length > 0)
                         .Distinct(StringComparer.OrdinalIgnoreCase),
                     context.Categories ?? []))
            Categories.Add(category);
        selectedCategory = AllCategories;

        Lines.CollectionChanged += (_, _) => RefreshTotals();
        ApplyMenuFilter();
        _ = UrlToImageConverter.PrefetchManyAsync(_menu.Select(m => m.ImagemUrl), 128);
        _ = LoadHistoryAsync();
        _ = LoadChannelsAsync();
    }

    /// <summary>Terminou: o pedido montado, ou null se o operador voltou sem criar.</summary>
    public event Action<DeliveryCreateRequest?>? Completed;

    public static IReadOnlyList<PaymentMethod> DefaultPaymentMethods() =>
    [
        new PaymentMethod { Id = "", Name = "Dinheiro", Type = "cash" },
        new PaymentMethod { Id = "", Name = "Pix", Type = "pix" },
        new PaymentMethod { Id = "", Name = "Cartão", Type = "card" },
        new PaymentMethod { Id = "", Name = "Fiado", Type = "credit_account" },
    ];

    public IReadOnlyList<Comanda> Comandas { get; }
    public IReadOnlyList<PaymentMethod> PaymentMethods { get; }
    public string OperatorName { get; }

    public ObservableCollection<string> Categories { get; } = new();
    public ObservableCollection<MenuItem> Products { get; } = new();
    public ObservableCollection<EditorLineViewModel> Lines { get; } = new();

    [ObservableProperty]
    private OrderStep step = OrderStep.Items;

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsDelivery), nameof(IsFicha), nameof(IsBalcao), nameof(NeedsPayment), nameof(Title), nameof(TotalText), nameof(KindLabel), nameof(CanUseCoupon), nameof(HasCoupon), nameof(CouponDiscountText))]
    private DeliveryKind selectedKind;

    [ObservableProperty]
    private string customerName;

    [ObservableProperty]
    private string customerPhone;

    [ObservableProperty]
    private string address = "";

    [ObservableProperty]
    private string deliveryFeeText = "0,00";

    /// <summary>Áreas de entrega cadastradas (vazio = taxa digitada à mão).</summary>
    public ObservableCollection<DeliveryArea> Areas { get; } = new();

    public bool HasAreas => Areas.Count > 0;

    /// <summary>Área escolhida: define a taxa e o pedido mínimo. null = taxa manual.</summary>
    [ObservableProperty]
    private DeliveryArea? selectedArea;

    partial void OnSelectedAreaChanged(DeliveryArea? value)
    {
        if (value != null) DeliveryFeeText = value.Fee.ToString("0.00", Pt);
    }

    [RelayCommand]
    private void ClearArea() => SelectedArea = null;

    [ObservableProperty]
    private string driverName = "";

    /// <summary>Acréscimo em R$ (tela de pagamento).</summary>
    [ObservableProperty]
    private string surchargeText = "";

    /// <summary>Desconto em R$; mantido em sincronia com <see cref="DiscountPercentText"/>.</summary>
    [ObservableProperty]
    private string discountText = "";

    [ObservableProperty]
    private string discountPercentText = "";

    /// <summary>"Observações para entrega" (para o entregador).</summary>
    [ObservableProperty]
    private string deliveryNotes = "";

    private bool _syncingDiscount;

    /// <summary>"Observação interna" do pedido (cozinha/entrega).</summary>
    [ObservableProperty]
    private string notes = "";

    [ObservableProperty]
    private Comanda? selectedComanda;

    [ObservableProperty]
    private string menuSearch = "";

    [ObservableProperty]
    private string selectedCategory;

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(ShowChange))]
    private PaymentMethod? selectedPayment;

    [ObservableProperty]
    private string changeForText = "";

    [ObservableProperty]
    private string? errorMessage;

    /// <summary>O pedido está sendo enviado: trava os botões para não criar duas vezes.</summary>
    [ObservableProperty]
    private bool isSubmitting;

    public bool IsStepItems => Step == OrderStep.Items;
    public bool IsStepPayment => Step == OrderStep.Payment;
    public bool IsDelivery => SelectedKind == DeliveryKind.Delivery;
    public bool IsBalcao => SelectedKind == DeliveryKind.Balcao;
    public bool IsFicha => SelectedKind == DeliveryKind.Ficha;

    /// <summary>Ficha é paga na comanda; delivery e balcão escolhem a forma já no lançamento.</summary>
    public bool NeedsPayment => SelectedKind != DeliveryKind.Ficha;

    public bool HasCustomer => !string.IsNullOrWhiteSpace(CustomerName) && !IsFicha;

    public bool ShowChange => SelectedPayment is { } p
        && (string.Equals(p.Type, "cash", StringComparison.OrdinalIgnoreCase)
            || p.Name.Contains("dinheiro", StringComparison.OrdinalIgnoreCase));

    public string KindLabel => DeliveryStatus.KindLabel(SelectedKind);

    public string Title => SelectedKind switch
    {
        DeliveryKind.Balcao => "Venda de balcão",
        DeliveryKind.Ficha => "Atendimento por ficha",
        _ => "Novo pedido de delivery",
    };

    public string SubtotalText => Subtotal.ToString("C", Pt);
    public string DeliveryFeeDisplay => (IsDelivery ? DeliveryFee : 0m).ToString("C", Pt);
    public string TotalText => Total.ToString("C", Pt);
    public string ItemsCountText => Lines.Sum(l => l.Qtd).ToString(Pt);

    private decimal Subtotal => Lines.Sum(l => l.Preco * l.Qtd);
    private decimal DeliveryFee => TryParseMoney(DeliveryFeeText, out var fee) ? fee : 0m;
    private decimal Surcharge => TryParseMoney(SurchargeText, out var s) ? s : 0m;
    private decimal Discount => TryParseMoney(DiscountText, out var d) ? d : 0m;
    private decimal Gross => Subtotal + (IsDelivery ? DeliveryFee : 0m) + Surcharge;
    private decimal Total => Math.Max(0m, Gross - Discount - CouponDiscount);

    partial void OnStepChanged(OrderStep value)
    {
        OnPropertyChanged(nameof(IsStepItems));
        OnPropertyChanged(nameof(IsStepPayment));
        ErrorMessage = null;
    }

    partial void OnSelectedPaymentChanged(PaymentMethod? value)
    {
        if (!ShowChange) ChangeForText = "";
    }

    partial void OnMenuSearchChanged(string value) => ApplyMenuFilter();

    partial void OnSelectedCategoryChanged(string value) => ApplyMenuFilter();

    partial void OnDeliveryFeeTextChanged(string value) => RefreshTotals();

    partial void OnSurchargeTextChanged(string value) => RefreshTotals();

    partial void OnDiscountTextChanged(string value)
    {
        if (!_syncingDiscount)
        {
            _syncingDiscount = true;
            try
            {
                var sub = Subtotal;
                DiscountPercentText = TryParseMoney(value, out var d) && d > 0 && sub > 0
                    ? Math.Round(d / sub * 100m, 2).ToString("0.##", Pt)
                    : "";
            }
            finally { _syncingDiscount = false; }
        }

        RefreshTotals();
    }

    partial void OnDiscountPercentTextChanged(string value)
    {
        if (_syncingDiscount) return;
        _syncingDiscount = true;
        try
        {
            DiscountText = TryParseMoney(value, out var pct) && pct > 0
                ? Math.Round(Subtotal * Math.Min(pct, 100m) / 100m, 2).ToString("0.00", Pt)
                : "";
        }
        finally { _syncingDiscount = false; }

        RefreshTotals();
    }

    partial void OnCustomerNameChanged(string value) => OnPropertyChanged(nameof(HasCustomer));

    private void RefreshTotals()
    {
        OnPropertyChanged(nameof(SubtotalText));
        OnPropertyChanged(nameof(DeliveryFeeDisplay));
        OnPropertyChanged(nameof(TotalText));
        OnPropertyChanged(nameof(ItemsCountText));
        OnPropertyChanged(nameof(CouponDiscountText));
    }

    private void ApplyMenuFilter()
    {
        var q = MenuSearch?.Trim() ?? "";
        IEnumerable<MenuItem> src = _menu;

        if (!string.IsNullOrWhiteSpace(SelectedCategory) &&
            !string.Equals(SelectedCategory, AllCategories, StringComparison.OrdinalIgnoreCase))
        {
            src = src.Where(m => string.Equals(m.Categoria, SelectedCategory, StringComparison.OrdinalIgnoreCase));
        }

        if (q.Length > 0)
        {
            src = src.Where(m =>
                TextSearch.ContainsIgnoreDiacritics(m.Nome, q) ||
                TextSearch.ContainsIgnoreDiacritics(m.Categoria, q));
        }

        Products.Clear();
        foreach (var m in src) Products.Add(m);
    }

    [RelayCommand]
    private void SelectCategory(string? category)
    {
        if (!string.IsNullOrWhiteSpace(category)) SelectedCategory = category;
    }

    // ───────────── itens ─────────────

    /// <summary>Carrinho do produto: adiciona direto; se o item tem grupo obrigatório, abre a janela de opções.</summary>
    [RelayCommand]
    private void AddItem(MenuItem? item)
    {
        if (item == null) return;
        if (item.OptionGroups.Any(g => g.Opcoes.Count > 0 && g.EffectiveMin > 0))
        {
            AddItemWithNote(item);
            return;
        }

        AddLine(item, null);
    }

    /// <summary>Botão de lista do produto: variações, adicionais, observação e quantidade do item.</summary>
    [RelayCommand]
    private void AddItemWithNote(MenuItem? item)
    {
        if (item == null) return;
        var picked = _pickOptions?.Invoke(item);
        if (picked == null) return; // cancelou
        AddLine(item, picked.Note, picked.Qty, picked.Options);
    }

    private void AddLine(MenuItem? item, string? note, int qty = 1, IReadOnlyList<ChosenOption>? options = null)
    {
        if (item == null) return;
        ErrorMessage = null;
        var cleanNote = string.IsNullOrWhiteSpace(note) ? null : note.Trim();
        var optionsKey = MenuOptionRules.Key(options);

        var existing = Lines.FirstOrDefault(l =>
            l.MenuItemId != null && l.MenuItemId == item.Id &&
            string.Equals(l.Note, cleanNote, StringComparison.Ordinal) &&
            string.Equals(l.OptionsKey, optionsKey, StringComparison.Ordinal));
        if (existing != null)
        {
            existing.Qtd = Math.Min(99, existing.Qtd + qty);
            return;
        }

        var line = new EditorLineViewModel(item, cleanNote, options) { Qtd = Math.Clamp(qty, 1, 99) };
        line.PropertyChanged += (_, e) =>
        {
            if (e.PropertyName == nameof(EditorLineViewModel.Qtd)) RefreshTotals();
        };
        Lines.Add(line);
    }

    [RelayCommand]
    private void BumpQty(EditorLineViewModel? line)
    {
        if (line == null) return;
        line.Qtd = Math.Min(99, line.Qtd + 1);
    }

    [RelayCommand]
    private void DropQty(EditorLineViewModel? line)
    {
        if (line == null) return;
        if (line.Qtd <= 1) Lines.Remove(line);
        else line.Qtd--;
    }

    [RelayCommand]
    private void RemoveLine(EditorLineViewModel? line)
    {
        if (line != null) Lines.Remove(line);
    }

    // ───────────── histórico do cliente ─────────────

    public ObservableCollection<HistoryEntryViewModel> HistoryOrders { get; } = new();

    /// <summary>Bullet do botão Histórico: quantos pedidos anteriores o cliente tem (até 20).</summary>
    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(HasHistory), nameof(HistoryBadgeText))]
    private int historyTotal;

    [ObservableProperty]
    private bool isHistoryOpen;

    [ObservableProperty]
    private bool historyUnavailable;

    public bool HasHistory => HistoryTotal > 0;
    public string HistoryBadgeText => HistoryTotal >= 20 ? "20+" : HistoryTotal.ToString();

    /// <summary>Só há histórico para delivery/balcão com cliente identificado (cadastro ou telefone).</summary>
    public bool CanShowHistory => !IsFicha && (_customerId != null || CustomerPhone.Count(char.IsDigit) >= 8);

    private async Task LoadHistoryAsync()
    {
        if (_loadHistory == null || !CanShowHistory) return;
        try
        {
            var orders = await _loadHistory(_customerId, CustomerPhone);
            HistoryOrders.Clear();
            foreach (var o in orders) HistoryOrders.Add(new HistoryEntryViewModel(o));
            HistoryTotal = HistoryOrders.Count;
            HistoryUnavailable = false;
        }
        catch (Exception ex)
        {
            // Servidor sem a consulta (ainda não publicada) ou sem rede: o painel avisa e o pedido segue normal.
            GrillFlow.Core.Logging.AppLog.Warn("Delivery", "Histórico do cliente indisponível", ex);
            HistoryUnavailable = true;
        }
    }

    [RelayCommand]
    private void ToggleHistory()
    {
        IsHistoryOpen = !IsHistoryOpen;
        if (IsHistoryOpen) IsChannelsOpen = false;
        HistoryDetail = null;
        if (IsHistoryOpen && HistoryOrders.Count == 0) _ = LoadHistoryAsync();
    }

    /// <summary>Pedido aberto no modal "Itens do Pedido nº N".</summary>
    [ObservableProperty]
    private HistoryEntryViewModel? historyDetail;

    [RelayCommand]
    private void OpenHistoryEntry(HistoryEntryViewModel? entry) => HistoryDetail = entry;

    [RelayCommand]
    private void CloseHistoryDetail() => HistoryDetail = null;

    /// <summary>REPETIR ITEM: adiciona uma linha do pedido anterior ao pedido atual.</summary>
    [RelayCommand]
    private void RepeatItem(HistoryLineViewModel? line)
    {
        if (line == null) return;
        ErrorMessage = null;
        var menuItem = _menu.FirstOrDefault(m => !string.IsNullOrWhiteSpace(line.Item.MenuItemId) && m.Id == line.Item.MenuItemId);
        if (menuItem == null)
        {
            ErrorMessage = $"\"{line.Nome}\" não está mais no cardápio.";
            return;
        }

        AddLine(menuItem, line.Item.Observacao, line.Item.EffectiveQty, line.Item.Opcoes);
        HistoryDetail = null;
        IsHistoryOpen = false;
    }

    /// <summary>Adiciona ao pedido atual os itens de um pedido anterior (os que saíram do cardápio são ignorados).</summary>
    [RelayCommand]
    private void RepeatOrder(HistoryEntryViewModel? entry)
    {
        if (entry == null) return;
        ErrorMessage = null;
        var missing = 0;
        foreach (var line in entry.Order.ParsedItems())
        {
            var menuItem = _menu.FirstOrDefault(m => !string.IsNullOrWhiteSpace(line.MenuItemId) && m.Id == line.MenuItemId);
            if (menuItem == null)
            {
                missing++;
                continue;
            }

            AddLine(menuItem, line.Observacao, line.EffectiveQty, line.Opcoes);
        }

        IsHistoryOpen = false;
        HistoryDetail = null;
        if (missing > 0)
            ErrorMessage = missing == 1
                ? "1 item do pedido anterior não está mais no cardápio e não foi adicionado."
                : $"{missing} itens do pedido anterior não estão mais no cardápio e não foram adicionados.";
    }

    // ───────────── cupom de desconto ─────────────

    private readonly Func<string, decimal, Task<Coupon>>? _validateCoupon;

    /// <summary>Cupom só em delivery/balcão e quando o servidor oferece a validação.</summary>
    public bool CanUseCoupon => !GrillAccess.IsHidden("Cupons") && _validateCoupon != null && !IsFicha;

    [ObservableProperty]
    private string couponCodeText = "";

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(HasCoupon), nameof(CouponDiscountText))]
    private Coupon? appliedCoupon;

    [ObservableProperty]
    private string? couponMessage;

    public bool HasCoupon => AppliedCoupon != null && CanUseCoupon;

    /// <summary>Desconto do cupom sobre os itens (nunca passa do que resta do total).</summary>
    private decimal CouponDiscount =>
        AppliedCoupon is null || !CanUseCoupon
            ? 0m
            : Math.Min(AppliedCoupon.DiscountFor(Subtotal), Math.Max(0m, Gross - Discount));

    public string CouponDiscountText => (-CouponDiscount).ToString("C", Pt);

    partial void OnAppliedCouponChanged(Coupon? value) => RefreshTotals();

    [RelayCommand]
    private async Task ApplyCouponAsync()
    {
        CouponMessage = null;
        var code = CouponCodeText.Trim().ToUpperInvariant();
        if (_validateCoupon == null || code.Length == 0) return;
        if (Subtotal <= 0)
        {
            CouponMessage = "Adicione itens antes de aplicar o cupom.";
            return;
        }

        try
        {
            AppliedCoupon = await _validateCoupon(code, Subtotal);
            CouponCodeText = "";
            CouponMessage = null;
        }
        catch (Exception ex)
        {
            AppliedCoupon = null;
            CouponMessage = GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message);
        }
    }

    [RelayCommand]
    private void RemoveCoupon()
    {
        AppliedCoupon = null;
        CouponMessage = null;
    }

    // ───────────── canais de venda ─────────────

    public ObservableCollection<SalesChannel> Channels { get; } = new();

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(ChannelLabel), nameof(HasChannel))]
    private SalesChannel? selectedChannel;

    /// <summary>Nº do pedido no canal externo (ex.: código do iFood).</summary>
    [ObservableProperty]
    private string externalNumber = "";

    [ObservableProperty]
    private bool isChannelsOpen;

    [ObservableProperty]
    private bool isManagingChannels;

    [ObservableProperty]
    private string? channelsMessage;

    public bool HasChannel => SelectedChannel != null;
    public string ChannelLabel => SelectedChannel?.Name ?? "Canal de venda";

    private static IReadOnlyList<SalesChannel> DefaultChannels() =>
        new[] { "Via telefone", "WhatsApp", "Balcão", "iFood", "Rappi", "Uber Eats", "99Food", "Site", "Central de pedidos" }
            .Select(n => new SalesChannel { Id = "", Name = n })
            .ToList();

    private async Task LoadChannelsAsync(string? keepName = null)
    {
        IReadOnlyList<SalesChannel> list;
        try
        {
            list = _channelGateway == null ? DefaultChannels() : await _channelGateway.Load();
            ChannelsMessage = null;
        }
        catch (Exception ex)
        {
            // Sem rede ou servidor antigo: oferece os canais padrão (sem id) e avisa que o cadastro precisa de conexão.
            GrillFlow.Core.Logging.AppLog.Warn("Delivery", "Canais de venda indisponíveis", ex);
            list = DefaultChannels();
            ChannelsMessage = "Sem conexão com o servidor: usando os canais padrão. Para cadastrar ou editar canais é preciso estar online.";
        }

        var wanted = keepName ?? SelectedChannel?.Name;
        Channels.Clear();
        foreach (var c in list.Where(c => c.Active)) Channels.Add(c);
        SelectedChannel =
            Channels.FirstOrDefault(c => string.Equals(c.Name, wanted, StringComparison.OrdinalIgnoreCase))
            ?? Channels.FirstOrDefault(c => string.Equals(c.Name, "Via telefone", StringComparison.OrdinalIgnoreCase))
            ?? Channels.FirstOrDefault();
    }

    [RelayCommand]
    private void ToggleChannels()
    {
        IsChannelsOpen = !IsChannelsOpen;
        if (IsChannelsOpen)
        {
            IsHistoryOpen = false;
            HistoryDetail = null;
        }
        else
        {
            IsManagingChannels = false;
        }
    }

    [RelayCommand]
    private void SelectChannel(SalesChannel? channel)
    {
        if (channel != null) SelectedChannel = channel;
    }

    /// <summary>SALVAR: mantém o canal e o nº do pedido escolhidos e fecha o painel.</summary>
    [RelayCommand]
    private void SaveChannels()
    {
        IsChannelsOpen = false;
        IsManagingChannels = false;
    }

    [RelayCommand]
    private void ToggleManageChannels() => IsManagingChannels = !IsManagingChannels;

    [RelayCommand]
    private async Task AddChannelAsync()
    {
        if (_channelGateway == null) return;
        var name = _channelGateway.Prompt("Nome do novo canal de venda:", "Novo canal", "");
        if (string.IsNullOrWhiteSpace(name)) return;
        await RunChannelChangeAsync(() => _channelGateway.Create(name.Trim()), name.Trim());
    }

    [RelayCommand]
    private async Task RenameChannelAsync(SalesChannel? channel)
    {
        if (_channelGateway == null || channel == null || string.IsNullOrWhiteSpace(channel.Id)) return;
        var name = _channelGateway.Prompt("Novo nome do canal:", "Renomear canal", channel.Name);
        if (string.IsNullOrWhiteSpace(name) || name.Trim() == channel.Name) return;
        await RunChannelChangeAsync(() => _channelGateway.Rename(channel.Id, name.Trim()), name.Trim());
    }

    [RelayCommand]
    private async Task RemoveChannelAsync(SalesChannel? channel)
    {
        if (_channelGateway == null || channel == null || string.IsNullOrWhiteSpace(channel.Id)) return;
        if (!_channelGateway.Confirm($"Remover o canal \"{channel.Name}\"? Pedidos antigos continuam com o nome dele.")) return;
        var keep = SelectedChannel?.Id == channel.Id ? null : SelectedChannel?.Name;
        await RunChannelChangeAsync(() => _channelGateway.Remove(channel.Id), keep);
    }

    private async Task RunChannelChangeAsync(Func<Task> change, string? keepName)
    {
        try
        {
            await change();
            await LoadChannelsAsync(keepName);
        }
        catch (Exception ex)
        {
            GrillFlow.Core.Logging.AppLog.Warn("Delivery", "Falha ao alterar canal de venda", ex);
            ChannelsMessage = string.IsNullOrWhiteSpace(ex.Message)
                ? "Não foi possível alterar o canal agora. Verifique a conexão."
                : GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message);
        }
    }

    // ───────────── etapas ─────────────

    /// <summary>VOLTAR: na etapa de pagamento volta aos itens; nos itens, sai da tela sem criar o pedido.</summary>
    [RelayCommand]
    private void Back()
    {
        if (Step == OrderStep.Payment)
        {
            Step = OrderStep.Items;
            return;
        }

        Completed?.Invoke(null);
    }

    [RelayCommand]
    private void GoToPayment()
    {
        ErrorMessage = null;
        if (Lines.Count == 0)
        {
            ErrorMessage = "Adicione pelo menos um item ao pedido.";
            return;
        }

        Step = OrderStep.Payment;
    }

    [RelayCommand]
    private void SelectPayment(PaymentMethod? method)
    {
        if (method == null) return;
        SelectedPayment = method;
        if (!ShowChange) ChangeForText = "";
    }

    [RelayCommand]
    private void Confirm()
    {
        if (IsSubmitting) return;
        var request = TryBuild();
        if (request != null) Completed?.Invoke(request);
    }

    /// <summary>Valida e monta o pedido. Em caso de erro, preenche <see cref="ErrorMessage"/> e devolve null.</summary>
    public DeliveryCreateRequest? TryBuild()
    {
        ErrorMessage = null;

        if (IsDelivery && !TryParseMoney(DeliveryFeeText, out _))
        {
            ErrorMessage = "Taxa de entrega inválida.";
            return null;
        }

        // Itens podem ter mudado depois de aplicar o cupom: confere de novo (o servidor também confere).
        if (HasCoupon && AppliedCoupon!.Error(Subtotal) is { } couponError)
        {
            ErrorMessage = couponError;
            return null;
        }

        if (IsDelivery && DeliveryAreaRules.MinOrderError(SelectedArea, Subtotal) is { } minOrderError)
        {
            ErrorMessage = minOrderError;
            return null;
        }

        if (!TryParseMoney(SurchargeText, out _))
        {
            ErrorMessage = "Acréscimo inválido.";
            return null;
        }

        if (!TryParseMoney(DiscountText, out _))
        {
            ErrorMessage = "Desconto inválido.";
            return null;
        }

        decimal? changeFor = null;
        if (NeedsPayment && ShowChange && !string.IsNullOrWhiteSpace(ChangeForText))
        {
            if (!TryParseMoney(ChangeForText, out var change))
            {
                ErrorMessage = "Valor do troco inválido.";
                return null;
            }

            if (change > 0) changeFor = change;
        }

        DeliveryPaymentInput? payment = NeedsPayment && SelectedPayment is { } p
            ? new DeliveryPaymentInput(p.Id, p.Name, p.Type)
            : null;

        var request = new DeliveryCreateRequest(
            SelectedKind,
            Lines.Select(l => new DeliveryLineInput(l.MenuItemId, l.Nome, l.Preco, l.Qtd, l.Note, l.Options)).ToList(),
            CustomerId: IsFicha ? null : _customerId,
            CustomerName: IsFicha ? SelectedComanda?.DisplayName : CustomerName,
            CustomerPhone: IsFicha ? null : CustomerPhone,
            Address: Address,
            ComandaId: IsFicha ? SelectedComanda?.Id : null,
            DeliveryFee: DeliveryFee,
            DriverName: IsDelivery ? DriverName : null,
            Notes: Notes,
            Payment: payment,
            ChangeFor: changeFor,
            RequirePayment: true,
            SalesChannelId: string.IsNullOrWhiteSpace(SelectedChannel?.Id) ? null : SelectedChannel!.Id,
            SalesChannelName: SelectedChannel?.Name,
            ExternalOrderNumber: ExternalNumber,
            Discount: IsFicha ? 0m : Discount,
            Surcharge: IsFicha ? 0m : Surcharge,
            DeliveryNotes: IsDelivery ? DeliveryNotes : null,
            CouponCode: HasCoupon ? AppliedCoupon!.Code : null,
            CouponDiscount: CouponDiscount);

        ErrorMessage = request.Validate();
        return ErrorMessage == null ? request : null;
    }

    public static bool TryParseMoney(string? text, out decimal value)
    {
        var raw = (text ?? "").Replace("R$", "").Trim();
        if (raw.Length == 0)
        {
            value = 0m;
            return true;
        }

        return decimal.TryParse(raw, NumberStyles.Number, Pt, out value) && value >= 0;
    }
}

/// <summary>Linha do painel "Últimos pedidos do cliente".</summary>
public sealed partial class HistoryEntryViewModel : ObservableObject
{
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    public HistoryEntryViewModel(DeliveryOrder order)
    {
        Order = order;
        DateText = order.CreatedAt is long ms and > 0
            ? DateTimeOffset.FromUnixTimeMilliseconds(ms).ToLocalTime().ToString("dd/MM/yyyy HH:mm", Pt)
            : "—";
        TotalText = order.EffectiveTotal.ToString("C", Pt);
        Items = order.ParsedItems().Select(i => new HistoryLineViewModel(i)).ToList();
        var number = order.DisplayNumber.TrimStart('#');
        Title = number is "" or "—" ? "Itens do Pedido" : $"Itens do Pedido nº {number}";
        KindLabel = DeliveryStatus.KindLabel(order.Kind);
    }

    public DeliveryOrder Order { get; }
    public string DateText { get; }
    public string TotalText { get; }
    public string KindLabel { get; }
    public IReadOnlyList<HistoryLineViewModel> Items { get; }
    public string Title { get; }
}

/// <summary>Linha da tabela do modal "Itens do Pedido": QTDE, DESCRIÇÃO, UNITÁRIO, TOTAL.</summary>
public sealed class HistoryLineViewModel
{
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    public HistoryLineViewModel(OrderLineItem item)
    {
        Item = item;
        Nome = item.Nome;
        Note = string.IsNullOrWhiteSpace(item.Observacao) ? null : item.Observacao.Trim();
        OptionsText = MenuOptionRules.Summary(item.Opcoes);
        Qtd = item.EffectiveQty;
        UnitText = item.Preco.ToString("C", Pt);
        TotalText = item.LineTotal.ToString("C", Pt);
    }

    public OrderLineItem Item { get; }
    public string Nome { get; }
    public string? Note { get; }

    /// <summary>Variações e adicionais da linha ("700ml, Morango"); vazio se não houve.</summary>
    public string OptionsText { get; }

    public bool HasOptions => OptionsText.Length > 0;
    public int Qtd { get; }
    public string UnitText { get; }
    public string TotalText { get; }
}
