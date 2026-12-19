using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Converters;
using GrillFlow.App.Services;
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
    string? OperatorName = null);

public enum OrderStep
{
    Items,
    Payment,
}

public sealed partial class EditorLineViewModel : ObservableObject
{
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    public EditorLineViewModel(MenuItem item, string? note = null)
    {
        MenuItemId = string.IsNullOrWhiteSpace(item.Id) ? null : item.Id;
        Nome = item.Nome;
        Preco = item.Preco;
        Note = string.IsNullOrWhiteSpace(note) ? null : note.Trim();
    }

    public string? MenuItemId { get; }
    public string Nome { get; }
    public decimal Preco { get; }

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
    private readonly Func<string, string?>? _promptNote;
    private readonly Func<string?, string?, Task<IReadOnlyList<DeliveryOrder>>>? _loadHistory;
    private readonly string? _customerId;

    public OrderScreenViewModel(
        DeliveryEditorContext context,
        Func<string, string?>? promptNote = null,
        Func<string?, string?, Task<IReadOnlyList<DeliveryOrder>>>? loadHistory = null)
    {
        _promptNote = promptNote;
        _loadHistory = loadHistory;
        _menu = context.Menu.Where(m => m.Ativo).OrderBy(m => m.Nome).ToList();
        foreach (var m in _menu) m.ImagemUrl = BrandingService.NormalizeMediaUrl(m.ImagemUrl);

        Comandas = context.Comandas.Where(c => c.IsOpen).OrderBy(c => c.ComandaNumber).ToList();
        PaymentMethods = context.PaymentMethods is { Count: > 0 } methods
            ? methods.Where(p => p.Active).ToList()
            : DefaultPaymentMethods();
        OperatorName = context.OperatorName ?? "";
        selectedKind = context.Kind;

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

        Categories.Add(AllCategories);
        foreach (var category in _menu
                     .Select(m => m.Categoria?.Trim())
                     .Where(x => !string.IsNullOrWhiteSpace(x))
                     .Distinct(StringComparer.OrdinalIgnoreCase)
                     .OrderBy(x => x, StringComparer.OrdinalIgnoreCase))
            Categories.Add(category!);
        selectedCategory = AllCategories;

        Lines.CollectionChanged += (_, _) => RefreshTotals();
        ApplyMenuFilter();
        _ = UrlToImageConverter.PrefetchManyAsync(_menu.Select(m => m.ImagemUrl), 128);
        _ = LoadHistoryAsync();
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
    [NotifyPropertyChangedFor(nameof(IsDelivery), nameof(IsFicha), nameof(IsBalcao), nameof(NeedsPayment), nameof(Title), nameof(TotalText), nameof(KindLabel))]
    private DeliveryKind selectedKind;

    [ObservableProperty]
    private string customerName;

    [ObservableProperty]
    private string customerPhone;

    [ObservableProperty]
    private string address = "";

    [ObservableProperty]
    private string deliveryFeeText = "0,00";

    [ObservableProperty]
    private string driverName = "";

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

    private decimal Subtotal => Lines.Sum(l => l.Preco * l.Qtd);
    private decimal DeliveryFee => TryParseMoney(DeliveryFeeText, out var fee) ? fee : 0m;
    private decimal Total => Subtotal + (IsDelivery ? DeliveryFee : 0m);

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

    partial void OnCustomerNameChanged(string value) => OnPropertyChanged(nameof(HasCustomer));

    private void RefreshTotals()
    {
        OnPropertyChanged(nameof(SubtotalText));
        OnPropertyChanged(nameof(DeliveryFeeDisplay));
        OnPropertyChanged(nameof(TotalText));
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

    [RelayCommand]
    private void AddItem(MenuItem? item) => AddLine(item, null);

    /// <summary>Botão de lista do produto: pede a observação do item (ex.: sem cebola) e adiciona.</summary>
    [RelayCommand]
    private void AddItemWithNote(MenuItem? item)
    {
        if (item == null) return;
        var note = _promptNote?.Invoke(item.Nome);
        if (note == null) return; // cancelou
        AddLine(item, note);
    }

    private void AddLine(MenuItem? item, string? note, int qty = 1)
    {
        if (item == null) return;
        ErrorMessage = null;
        var cleanNote = string.IsNullOrWhiteSpace(note) ? null : note.Trim();

        var existing = Lines.FirstOrDefault(l =>
            l.MenuItemId != null && l.MenuItemId == item.Id &&
            string.Equals(l.Note, cleanNote, StringComparison.Ordinal));
        if (existing != null)
        {
            existing.Qtd = Math.Min(99, existing.Qtd + qty);
            return;
        }

        var line = new EditorLineViewModel(item, cleanNote) { Qtd = Math.Clamp(qty, 1, 99) };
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
        if (IsHistoryOpen && HistoryOrders.Count == 0) _ = LoadHistoryAsync();
    }

    [RelayCommand]
    private void ToggleHistoryEntry(HistoryEntryViewModel? entry)
    {
        if (entry != null) entry.IsExpanded = !entry.IsExpanded;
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

            AddLine(menuItem, line.Observacao, line.EffectiveQty);
        }

        IsHistoryOpen = false;
        if (missing > 0)
            ErrorMessage = missing == 1
                ? "1 item do pedido anterior não está mais no cardápio e não foi adicionado."
                : $"{missing} itens do pedido anterior não estão mais no cardápio e não foram adicionados.";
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
            Lines.Select(l => new DeliveryLineInput(l.MenuItemId, l.Nome, l.Preco, l.Qtd, l.Note)).ToList(),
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
            RequirePayment: true);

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
        Lines = order.ParsedItems()
            .Select(i => $"{i.EffectiveQty}× {i.Nome}" + (string.IsNullOrWhiteSpace(i.Observacao) ? "" : $" ({i.Observacao})"))
            .ToList();
        KindLabel = DeliveryStatus.KindLabel(order.Kind);
    }

    public DeliveryOrder Order { get; }
    public string DateText { get; }
    public string TotalText { get; }
    public string KindLabel { get; }
    public IReadOnlyList<string> Lines { get; }

    [ObservableProperty]
    private bool isExpanded;
}
