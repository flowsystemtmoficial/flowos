using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using GrillFlow.Offline;

namespace GrillFlow.App.ViewModels;

/// <summary>Caixa &amp; Balcão: carrinho, recebimento e controle do turno aberto.</summary>
public sealed partial class CaixaViewModel : ViewModelBase
{
    private readonly AuthService _auth;
    private readonly GrillApiService _api;
    private readonly SyncEngineAdapter _sync;
    private readonly IDialogService _dialogs;
    private readonly CaixaStateService _caixaState;
    private readonly CaixaOperationsService _ops;
    private readonly System.Globalization.CultureInfo _pt = System.Globalization.CultureInfo.GetCultureInfo("pt-BR");

    private List<MenuItem> _menu = [];
    private List<MenuCategory> _menuCategories = [];

    public ObservableCollection<CaixaMovement> Movements { get; } = new();
    public ObservableCollection<MenuItem> FilteredMenu { get; } = new();
    public ObservableCollection<string> Categories { get; } = new();
    public ObservableCollection<CounterCartLine> Cart { get; } = new();
    public ObservableCollection<PaymentMethod> PaymentMethods { get; } = new();

    [ObservableProperty] private CaixaSession? current;
    [ObservableProperty] private string menuSearch = "";
    [ObservableProperty] private string? selectedCategory;
    [ObservableProperty] private PaymentMethod? selectedPayment;
    [ObservableProperty] private string receivedText = "";
    [ObservableProperty] private string changeText = "R$ 0,00";
    [ObservableProperty] private string tenderHint = "";
    [ObservableProperty] private string totalText = "R$ 0,00";
    [ObservableProperty] private string receiveLabel = "Receber";
    [ObservableProperty] private string lastSaleText = "";
    [ObservableProperty] private bool showMovements;
    [ObservableProperty] private string statusLabel = "FECHADO";
    [ObservableProperty] private string statusColor = "#FF9AA0A6";
    [ObservableProperty] private string balanceText = "R$ 0,00";
    [ObservableProperty] private string openingText = "R$ 0,00";
    [ObservableProperty] private string movementsCountText = "0";
    [ObservableProperty] private bool hasMovements;
    [ObservableProperty] private string sessionMeta = "";

    public bool IsCaixaOpen => Current?.IsOpen == true;
    public bool IsCartEmpty => Cart.Count == 0;
    public bool IsCash => SelectedPayment is { } p && string.Equals(p.Type, "cash", StringComparison.OrdinalIgnoreCase);

    private decimal Total => Cart.Sum(l => l.Total);

    public CaixaViewModel(GrillApiService api, SyncEngineAdapter sync, IDialogService dialogs, CaixaStateService caixaState, AuthService auth, CaixaOperationsService ops)
    {
        _ops = ops;
        _auth = auth;
        _api = api;
        _sync = sync;
        _dialogs = dialogs;
        _caixaState = caixaState;
        ShowPaymentMethods(OrderScreenViewModel.DefaultPaymentMethods());
    }

    partial void OnCurrentChanged(CaixaSession? value)
    {
        RefreshStatus();
        // O header mostra o mesmo caixa: mantém os dois em sincronia.
        _caixaState.Publish(value);
    }

    partial void OnMenuSearchChanged(string value) => ApplyMenuFilter();

    partial void OnSelectedCategoryChanged(string? value) => ApplyMenuFilter();

    partial void OnReceivedTextChanged(string value) => RefreshTender();

    partial void OnSelectedPaymentChanged(PaymentMethod? value)
    {
        OnPropertyChanged(nameof(IsCash));
        if (!IsCash) ReceivedText = "";
        RefreshTender();
    }

    private void RefreshStatus()
    {
        var open = Current?.IsOpen == true;
        StatusLabel = open ? "ABERTO" : "FECHADO";
        StatusColor = open ? "#FF4CAF50" : "#FF9AA0A6";
        BalanceText = (Current?.CurrentBalance ?? 0m).ToString("C", _pt);
        OpeningText = (Current?.OpeningBalance ?? 0m).ToString("C", _pt);
        SessionMeta = open && Current?.OpenedBy != null
            ? $"Aberto por {FormatPerson(Current.OpenedBy)}"
            : "Aguardando abertura";
        OnPropertyChanged(nameof(IsCaixaOpen));
        CounterSaleCommand.NotifyCanExecuteChanged();
    }

    private void RefreshTender()
    {
        var total = Total;
        var error = CounterCart.Tender(total, IsCash ? ReceivedText : null, out var change);
        TotalText = total.ToString("C", _pt);
        ChangeText = change.ToString("C", _pt);
        TenderHint = Cart.Count > 0 ? error ?? "" : "";
        ReceiveLabel = Cart.Count > 0 ? $"Receber {TotalText}" : "Receber";
        CounterSaleCommand.NotifyCanExecuteChanged();
    }

    private void SetCart(List<CounterCartLine> lines)
    {
        Cart.Clear();
        foreach (var line in lines) Cart.Add(line);
        OnPropertyChanged(nameof(IsCartEmpty));
        RefreshTender();
    }

    private void ApplyMenuFilter()
    {
        var q = MenuSearch?.Trim() ?? "";
        // Com busca digitada procura em todas as categorias.
        var src = q.Length > 0
            ? _menu.Where(m =>
                TextSearch.ContainsIgnoreDiacritics(m.Nome, q) ||
                TextSearch.ContainsIgnoreDiacritics(m.Categoria, q))
            : _menu.Where(m => m.Categoria == SelectedCategory);

        FilteredMenu.Clear();
        foreach (var item in src) FilteredMenu.Add(item);
    }

    private void FillMenu(IEnumerable<MenuItem> items)
    {
        _menu = items.Where(m => m.Ativo).ToList();

        // Espetinhos primeiro; o resto na ordem do cadastro.
        var order = _menuCategories.GroupBy(c => c.Nome, StringComparer.OrdinalIgnoreCase)
            .ToDictionary(g => g.Key, g => g.Min(c => c.Ordem), StringComparer.OrdinalIgnoreCase);
        var names = _menu.Select(m => m.Categoria).Distinct()
            .OrderBy(n => n.Equals("Espetinhos", StringComparison.OrdinalIgnoreCase) ? 0
                : n.StartsWith("Espetinho", StringComparison.OrdinalIgnoreCase) ? 1 : 2)
            .ThenBy(n => order.TryGetValue(n, out var position) ? position : int.MaxValue)
            .ThenBy(n => n, StringComparer.CurrentCultureIgnoreCase)
            .ToList();

        var selected = SelectedCategory;
        if (!names.SequenceEqual(Categories))
        {
            Categories.Clear();
            foreach (var name in names) Categories.Add(name);
        }
        SelectedCategory = selected != null && names.Contains(selected) ? selected : names.FirstOrDefault();
        ApplyMenuFilter();
    }

    private void ShowPaymentMethods(IEnumerable<PaymentMethod> methods)
    {
        var selected = SelectedPayment;
        PaymentMethods.Clear();
        // Fiado exige cliente: fica na mesa e na comanda.
        foreach (var m in methods.Where(m => m.Active && m.Type != "credit_account"))
            PaymentMethods.Add(m);
        SelectedPayment = PaymentMethods.FirstOrDefault(m => m.Name == selected?.Name) ?? PaymentMethods.FirstOrDefault();
    }

    private static string FormatPerson(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw)) return "equipe";
        var value = raw.Contains('@') ? raw.Split('@')[0] : raw;
        value = value.Replace('.', ' ').Replace('_', ' ').Trim();
        var parts = value.Split(' ', StringSplitOptions.RemoveEmptyEntries);
        if (parts.Length == 0) return "equipe";
        return string.Join(' ', parts.Select(p =>
            char.ToUpperInvariant(p[0]) + (p.Length > 1 ? p[1..].ToLowerInvariant() : "")));
    }

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadCoreAsync);

    private async Task ReloadCoreAsync()
    {
        ShowCached();

        // As buscas partem juntas; a tela não soma o tempo de uma com o da outra.
        var caixa = _caixaState.RefreshAsync();
        var movements = _api.GetCaixaMovementsAsync();
        var categories = _api.GetMenuCategoriesAsync();
        var config = _api.GetConfigAsync();
        var menu = _sync.GetMenuItemsAsync();

        await caixa;
        Current = _caixaState.Current;

        RefreshStatus();
        Movements.Clear();
        try
        {
            foreach (var m in await movements) Movements.Add(m);
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            // movimentos não estão no snapshot — lista vazia offline
        }

        try
        {
            _menuCategories = await categories;
            if ((await config)?.PaymentMethods is { Count: > 0 } methods) ShowPaymentMethods(methods);
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            // offline: categorias em ordem alfabética e formas de pagamento padrão
        }

        MovementsCountText = Movements.Count.ToString();
        HasMovements = Movements.Count > 0;
        FillMenu(await menu);
    }

    /// <summary>Na primeira carga, mostra o último caixa e cardápio do disco enquanto o servidor responde.</summary>
    private void ShowCached()
    {
        if (_menu.Count > 0) return;
        if (Current == null && _sync.GetCachedCaixa() is { } cached)
            Current = cached;
        FillMenu(_sync.GetCachedMenu());
    }

    [RelayCommand]
    private void AddItem(MenuItem? item)
    {
        if (item == null) return;
        LastSaleText = "";
        ShowMovements = false;
        SetCart(CounterCart.Add(Cart, item));
    }

    /// <summary>Enter na busca: adiciona o primeiro resultado e limpa o campo.</summary>
    [RelayCommand]
    private void AddFirstMatch()
    {
        if (string.IsNullOrWhiteSpace(MenuSearch) || FilteredMenu.Count == 0) return;
        AddItem(FilteredMenu[0]);
        MenuSearch = "";
    }

    [RelayCommand]
    private void IncreaseLine(CounterCartLine? line)
    {
        if (line != null) SetCart(CounterCart.Change(Cart, line.MenuItemId, 1));
    }

    [RelayCommand]
    private void DecreaseLine(CounterCartLine? line)
    {
        if (line != null) SetCart(CounterCart.Change(Cart, line.MenuItemId, -1));
    }

    [RelayCommand]
    private void RemoveLine(CounterCartLine? line)
    {
        if (line != null) SetCart(CounterCart.Change(Cart, line.MenuItemId, -line.Quantity));
    }

    [RelayCommand]
    private void ClearCart()
    {
        SetCart([]);
        ReceivedText = "";
    }

    /// <summary>Atalho de nota; vazio = valor exato.</summary>
    [RelayCommand]
    private void QuickReceived(string? value) => ReceivedText = value ?? "";

    [RelayCommand]
    private void ToggleMovements() => ShowMovements = !ShowMovements;

    [RelayCommand]
    private async Task AbrirAsync()
    {
        var lastBalance = await _caixaState.GetLastClosingBalanceAsync();
        var operatorName = GrillAccess.FormatDisplayName(
            _auth.Session.Context?.User?.Username ?? _auth.Session.User?.Email,
            _auth.Session.User?.Email ?? _auth.Session.Context?.User?.Email);
        var opening = _dialogs.EditCaixaOpening(operatorName, lastBalance);
        if (opening == null) return;
        await AbrirCoreAsync(opening);
    }

    private async Task AbrirCoreAsync(CaixaOpeningResult opening) => await RunBusyAsync(async () =>
    {
        var message = await _caixaState.OpenAsync(opening.Balance, opening.Notes);
        await ReloadCoreAsync();
        ErrorMessage = message;
    });

    [RelayCommand]
    private async Task FecharAsync()
    {
        // O serviço compartilhado com o header mantém o CaixaStateService atualizado.
        _caixaState.Publish(Current);
        var message = await _ops.CloseAsync();
        await RunBusyAsync(ReloadCoreAsync);
        ErrorMessage = message;
    }

    [RelayCommand]
    private async Task SangriaAsync()
    {
        _caixaState.Publish(Current);
        var message = await _ops.RetiradaAsync();
        await RunBusyAsync(ReloadCoreAsync);
        ErrorMessage = message;
    }

    [RelayCommand]
    private async Task SuprimentoAsync()
    {
        _caixaState.Publish(Current);
        var message = await _ops.ReforcoAsync();
        await RunBusyAsync(ReloadCoreAsync);
        ErrorMessage = message;
    }

    private bool CanCounterSale() =>
        IsCaixaOpen && Cart.Count > 0 && SelectedPayment != null
        && CounterCart.Tender(Total, IsCash ? ReceivedText : null, out _) == null;

    [RelayCommand(CanExecute = nameof(CanCounterSale))]
    private async Task CounterSaleAsync()
    {
        var method = SelectedPayment!;
        var total = Total;
        CounterCart.Tender(total, IsCash ? ReceivedText : null, out var change);
        var sale = new
        {
            items = Cart.Select(l => new
            {
                menuItemId = l.MenuItemId,
                nome = l.Nome,
                quantidade = l.Quantity,
                qtd = l.Quantity,
                preco = l.Preco,
            }).ToArray(),
            paymentMethodId = string.IsNullOrWhiteSpace(method.Id) ? null : method.Id,
            paymentMethodName = method.Name,
            paymentType = method.Type,
        };
        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:counterSale:create",
                sale,
                ct => _api.CounterSaleAsync(sale, ct));

            // Só limpa o carrinho depois de a venda ser aceita (ou entrar na fila offline).
            ClearCart();
            LastSaleText = $"Recebido {total.ToString("C", _pt)} em {method.Name}"
                + (change > 0 ? $" · troco {change.ToString("C", _pt)}" : "")
                + (result.QueuedOffline ? " · offline, vai sincronizar" : "");
            await ReloadCoreAsync();
        });
    }
}
