using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using GrillFlow.Offline;

namespace GrillFlow.App.ViewModels;

public sealed partial class CaixaViewModel : ViewModelBase
{
    private readonly AuthService _auth;
    private readonly GrillApiService _api;
    private readonly SyncEngineAdapter _sync;
    private readonly IDialogService _dialogs;
    private readonly PrintService _print;
    private readonly CaixaStateService _caixaState;
    private readonly System.Globalization.CultureInfo _pt = System.Globalization.CultureInfo.GetCultureInfo("pt-BR");

    public ObservableCollection<CaixaMovement> Movements { get; } = new();
    public ObservableCollection<CaixaSession> History { get; } = new();
    public ObservableCollection<MenuItem> Menu { get; } = new();
    public ObservableCollection<MenuItem> FilteredMenu { get; } = new();

    private List<MenuItem> _menuMatches = [];
    private const int MenuPageSize = 5;

    [ObservableProperty]
    private CaixaSession? current;

    [ObservableProperty]
    private decimal openingBalance = 100;

    [ObservableProperty]
    private MenuItem? counterItem;

    [ObservableProperty]
    private int counterQty = 1;

    [ObservableProperty]
    private string menuSearch = "";

    [ObservableProperty]
    private int menuPageIndex;

    [ObservableProperty]
    private string menuPageText = "1 / 1";

    [ObservableProperty]
    private bool canPrevMenuPage;

    [ObservableProperty]
    private bool canNextMenuPage;

    [ObservableProperty]
    private string statusLabel = "FECHADO";

    [ObservableProperty]
    private string statusColor = "#FF9AA0A6";

    [ObservableProperty]
    private string statusHint = "Abra o caixa para iniciar o turno";

    [ObservableProperty]
    private string balanceText = "R$ 0,00";

    [ObservableProperty]
    private string openingText = "R$ 0,00";

    [ObservableProperty]
    private string movementsCountText = "0";

    [ObservableProperty]
    private bool hasMovements;

    [ObservableProperty]
    private bool hasHistory;

    [ObservableProperty]
    private string counterTotalText = "R$ 0,00";

    [ObservableProperty]
    private string sessionMeta = "";

    public bool IsCaixaOpen => Current?.IsOpen == true;

    public CaixaViewModel(GrillApiService api, SyncEngineAdapter sync, IDialogService dialogs, PrintService print, CaixaStateService caixaState, AuthService auth)
    {
        _auth = auth;
        _api = api;
        _sync = sync;
        _dialogs = dialogs;
        _print = print;
        _caixaState = caixaState;
    }

    partial void OnCurrentChanged(CaixaSession? value)
    {
        RefreshStatus();
        // O header mostra o mesmo caixa: mantém os dois em sincronia.
        _caixaState.Publish(value);
    }

    partial void OnCounterItemChanged(MenuItem? value) => RefreshCounterTotal();

    partial void OnCounterQtyChanged(int value) => RefreshCounterTotal();

    partial void OnMenuSearchChanged(string value) => ApplyMenuFilter();

    private void RefreshStatus()
    {
        var open = Current?.IsOpen == true;
        StatusLabel = open ? "ABERTO" : "FECHADO";
        StatusColor = open ? "#FF4CAF50" : "#FF9AA0A6";
        StatusHint = open
            ? "Turno em operação — vendas e movimentos ativos"
            : "Abra o caixa para iniciar o turno";
        BalanceText = (Current?.CurrentBalance ?? 0m).ToString("C", _pt);
        OpeningText = (Current?.OpeningBalance ?? OpeningBalance).ToString("C", _pt);
        SessionMeta = open && Current?.OpenedBy != null
            ? $"Aberto por {FormatPerson(Current.OpenedBy)}"
            : "Aguardando abertura";
        OnPropertyChanged(nameof(IsCaixaOpen));
        RefreshCounterTotal();
    }

    private void RefreshCounterTotal()
    {
        var qty = Math.Max(1, CounterQty);
        var total = (CounterItem?.Preco ?? 0m) * qty;
        CounterTotalText = total.ToString("C", _pt);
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

        if (CounterItem != null && FilteredMenu.All(m => m.Id != CounterItem.Id))
        {
            // mantém seleção fora da página atual
        }
        else if (CounterItem == null && FilteredMenu.Count > 0)
        {
            CounterItem = FilteredMenu[0];
        }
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
        try
        {
            Current = await _api.GetCaixaAsync();
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            Current = _sync.GetCachedCaixa();
            ErrorMessage = "Caixa offline — dados do último sync";
        }

        RefreshStatus();
        Movements.Clear();
        History.Clear();
        try
        {
            foreach (var m in await _api.GetCaixaMovementsAsync()) Movements.Add(m);
            foreach (var h in await _api.GetCaixaHistoryAsync()) History.Add(h);
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            // movimentos não estão no snapshot — lista vazia offline
        }

        MovementsCountText = Movements.Count.ToString();
        HasMovements = Movements.Count > 0;
        HasHistory = History.Count > 0;
        Menu.Clear();
        foreach (var i in await _sync.GetMenuItemsAsync()) Menu.Add(i);
        ApplyMenuFilter();
        if (CounterItem == null && FilteredMenu.Count > 0)
            CounterItem = FilteredMenu[0];
    }

    [RelayCommand]
    private void SelectMenuItem(MenuItem? item)
    {
        if (item == null) return;
        CounterItem = item;
    }

    [RelayCommand]
    private void BumpQty(string? delta)
    {
        if (!int.TryParse(delta, out var d)) d = 1;
        CounterQty = Math.Clamp(CounterQty + d, 1, 99);
    }

    [RelayCommand]
    private async Task AbrirAsync()
    {
        var lastBalance = await _caixaState.GetLastClosingBalanceAsync();
        var operatorName = GrillAccess.FormatDisplayName(
            _auth.Session.Context?.User?.Username ?? _auth.Session.User?.Email,
            _auth.Session.User?.Email ?? _auth.Session.Context?.User?.Email);
        var opening = _dialogs.EditCaixaOpening(operatorName, lastBalance, OpeningBalance);
        if (opening == null) return;
        OpeningBalance = opening.Balance;
        await AbrirCoreAsync(opening);
    }

    private async Task AbrirCoreAsync(CaixaOpeningResult opening) => await RunBusyAsync(async () =>
    {
        var balance = opening.Balance;
        var notes = opening.Notes;
        var result = await _sync.MutateAsync(
            "grill:abrirCaixa",
            new { openingBalance = balance, initialBalance = balance, notes },
            ct => _api.AbrirCaixaAsync(balance, notes: notes, ct: ct));
        if (result.QueuedOffline)
        {
            // Offline: marca aberto localmente para a UI reagir na hora
            Current = new CaixaSession
            {
                Id = Guid.NewGuid().ToString("N"),
                Status = "aberto",
                OpeningBalance = balance,
                OpeningNotes = notes,
                CurrentBalance = balance,
                OpenedAt = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds(),
            };
            ErrorMessage = result.Message;
            RefreshStatus();
            return;
        }

        await ReloadCoreAsync();
    });

    [RelayCommand]
    private async Task FecharAsync()
    {
        if (Current == null || !Current.IsOpen)
        {
            ErrorMessage = "Não há caixa aberto para fechar.";
            return;
        }

        var caixaId = Current.Id;
        if (string.IsNullOrWhiteSpace(caixaId))
        {
            ErrorMessage = "Caixa sem identificador. Atualize a tela e tente de novo.";
            return;
        }

        var openTables = 0;
        try
        {
            var tables = await _sync.GetTablesAsync();
            openTables = tables.Count(t =>
            {
                var key = t.StatusKey;
                return key is not "livre" and not "agrupada";
            });
        }
        catch
        {
            openTables = 0;
        }

        if (openTables > 0)
        {
            ErrorMessage = $"Há {openTables} mesa(s) aberta(s). Finalize ou cancele antes de fechar o caixa.";
            _dialogs.Info(ErrorMessage);
            return;
        }

        if (!_dialogs.Confirm("Fechar o caixa atual?\n\nNovas vendas ficarão bloqueadas até abrir o caixa novamente."))
            return;

        var opening = Current.OpeningBalance;
        var balance = Current.CurrentBalance;

        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:fecharCaixa",
                new { id = caixaId },
                ct => _api.FecharCaixaAsync(caixaId, ct));
            _print.PrintReceipt("Fechamento de Caixa",
                new[]
                {
                    $"Saldo abertura: {opening:C}",
                    $"Saldo atual: {balance:C}",
                    $"Em {DateTime.Now:g}",
                    result.QueuedOffline ? "(offline — sync pendente)" : "",
                }.Where(s => !string.IsNullOrWhiteSpace(s)).ToArray());
            if (result.QueuedOffline)
                ErrorMessage = result.Message;
            else
                ErrorMessage = null;
            await ReloadCoreAsync();
        });
    }

    [RelayCommand]
    private async Task SangriaAsync()
    {
        var text = _dialogs.Prompt("Valor da sangria:");
        if (!decimal.TryParse(text, out var amount)) return;
        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:caixa:sangria",
                new { amount, description = "Sangria PDV" },
                ct => _api.SangriaAsync(amount, "Sangria PDV", ct));
            if (result.QueuedOffline)
                ErrorMessage = result.Message;
            await ReloadCoreAsync();
        });
    }

    [RelayCommand]
    private async Task SuprimentoAsync()
    {
        var text = _dialogs.Prompt("Valor do suprimento:");
        if (!decimal.TryParse(text, out var amount)) return;
        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:caixa:suprimento",
                new { amount, description = "Suprimento PDV" },
                ct => _api.SuprimentoAsync(amount, "Suprimento PDV", ct));
            if (result.QueuedOffline)
                ErrorMessage = result.Message;
            await ReloadCoreAsync();
        });
    }

    [RelayCommand]
    private async Task CounterSaleAsync()
    {
        if (CounterItem == null)
        {
            ErrorMessage = "Selecione um item (F2 = venda balcão)";
            return;
        }
        if (!IsCaixaOpen)
        {
            ErrorMessage = "Abra o caixa antes de registrar venda balcão.";
            return;
        }
        var qty = Math.Max(1, CounterQty);
        var itemName = CounterItem.Nome;
        var sale = new
        {
            items = new[]
            {
                new
                {
                    menuItemId = CounterItem.Id,
                    nome = CounterItem.Nome,
                    quantidade = qty,
                    qtd = qty,
                    preco = CounterItem.Preco,
                }
            },
            paymentMethod = "Dinheiro",
        };
        await RunBusyAsync(async () =>
        {
            var result = await _sync.MutateAsync(
                "grill:counterSale:create",
                sale,
                ct => _api.CounterSaleAsync(sale, ct));
            CounterQty = 1;
            _dialogs.Info(result.QueuedOffline
                ? $"Venda balcão offline: {itemName} x{qty}"
                : $"Venda balcão: {itemName} x{qty}");
            await ReloadCoreAsync();
        });
    }
}
