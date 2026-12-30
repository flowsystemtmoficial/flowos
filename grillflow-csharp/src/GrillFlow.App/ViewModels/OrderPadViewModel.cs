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

/// <summary>
/// Lançamento de pedido usado por Mesas e Comandas: cardápio (categorias, busca, quantidade),
/// carrinho "não enviados" e itens já enviados. As telas são <c>OrderPanelView</c> e <c>ProductGridView</c>:
/// o que for corrigido aqui vale para as duas.
/// </summary>
public abstract partial class OrderPadViewModel : ViewModelBase
{
    protected static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");
    private const string AllCategories = "Todos";

    protected readonly GrillApiService _api;
    protected readonly SyncEngineAdapter _sync;
    protected readonly IDialogService _dialogs;
    protected readonly PrintService _print;
    protected readonly PrinterSettingsService _printSettings;

    private bool _menuLoaded;
    private List<MenuCategory> _menuCategories = [];

    public ObservableCollection<MenuItem> Menu { get; } = new();
    public ObservableCollection<MenuItem> FilteredMenu { get; } = new();
    public ObservableCollection<string> Categories { get; } = new();
    public ObservableCollection<MesaOrderLine> OrderLines { get; } = new();

    /// <summary>Itens escolhidos e ainda não enviados à cozinha.</summary>
    public ObservableCollection<CartLineViewModel> CartLines { get; } = new();

    /// <summary>Itens já enviados, agrupados pelo horário do pedido.</summary>
    public ObservableCollection<SentOrderGroup> SentGroups { get; } = new();

    [ObservableProperty]
    private MenuItem? selectedMenuItem;

    [ObservableProperty]
    private int quantity = 1;

    [ObservableProperty]
    private string menuSearch = "";

    [ObservableProperty]
    private string selectedCategory = AllCategories;

    [ObservableProperty]
    private bool canLaunchItems;

    [ObservableProperty]
    private bool showSentItems = true;

    [ObservableProperty]
    private bool hasCart;

    [ObservableProperty]
    private string cartTotalText = "";

    /// <summary>Falso para garçom e cozinheiro: esconde fechar, cancelar e remover item.</summary>
    public bool CanHandleMoney { get; }

    protected bool MenuLoaded => _menuLoaded;

    protected OrderPadViewModel(
        GrillApiService api,
        SyncEngineAdapter sync,
        IDialogService dialogs,
        PrintService print,
        PrinterSettingsService printSettings,
        ISessionStore session)
    {
        CanHandleMoney = GrillAccess.CanHandleMoney(session);
        _api = api;
        _sync = sync;
        _dialogs = dialogs;
        _print = print;
        _printSettings = printSettings;
    }

    /// <summary>Há mesa ou comanda escolhida para receber os itens?</summary>
    protected abstract bool HasTarget { get; }

    /// <summary>
    /// Manda todo o carrinho para a cozinha em um único pedido.
    /// Devolve false se nada foi enviado (os itens continuam na tela).
    /// </summary>
    protected abstract Task<bool> SendCartCoreAsync();

    protected virtual void OnCartChanged()
    {
    }

    protected virtual void OnNoTarget()
    {
    }

    [RelayCommand]
    private async Task SendCartAsync() => await SendCartCoreAsync();

    // ── Cardápio ────────────────────────────────────────────────────────────────

    protected void ApplyMenuItems(IEnumerable<MenuItem> menu)
    {
        Menu.Clear();
        foreach (var m in menu.Where(i => i.Ativo))
        {
            m.ImagemUrl = BrandingService.NormalizeMediaUrl(m.ImagemUrl);
            Menu.Add(m);
        }

        var cats = CategoryOrder.Sort(
            Menu.Select(m => m.Categoria?.Trim() ?? "")
                .Where(c => c.Length > 0)
                .Distinct(StringComparer.OrdinalIgnoreCase),
            _menuCategories);

        var previous = SelectedCategory;
        Categories.Clear();
        Categories.Add(AllCategories);
        foreach (var c in cats)
            Categories.Add(c);

        SelectedCategory = _menuLoaded && Categories.Contains(previous, StringComparer.OrdinalIgnoreCase)
            ? previous
            : DefaultCategory();

        _menuLoaded = true;
        ApplyMenuFilter();
        _ = UrlToImageConverter.PrefetchManyAsync(Menu.Select(m => m.ImagemUrl), 128);
    }

    /// <summary>Espetinhos; sem essa categoria, a primeira da lista.</summary>
    protected string DefaultCategory() =>
        Categories.FirstOrDefault(c => c.Equals(CategoryOrder.First, StringComparison.OrdinalIgnoreCase))
        ?? (Categories.Count > 1 ? Categories[1] : AllCategories);

    protected async Task LoadMenuCategoriesAsync()
    {
        try
        {
            _menuCategories = await _api.GetMenuCategoriesAsync();
        }
        catch
        {
            // sem rede: ordem alfabética
        }
    }

    partial void OnMenuSearchChanged(string value) => ApplyMenuFilter();
    partial void OnSelectedCategoryChanged(string value) => ApplyMenuFilter();

    private void ApplyMenuFilter()
    {
        FilteredMenu.Clear();
        var q = (MenuSearch ?? "").Trim();
        IEnumerable<MenuItem> src = Menu;

        if (!string.IsNullOrWhiteSpace(SelectedCategory) &&
            !string.Equals(SelectedCategory, AllCategories, StringComparison.OrdinalIgnoreCase))
        {
            src = src.Where(m =>
                string.Equals(m.Categoria, SelectedCategory, StringComparison.OrdinalIgnoreCase));
        }

        if (!string.IsNullOrWhiteSpace(q))
        {
            src = src.Where(m =>
                TextSearch.ContainsIgnoreDiacritics(m.Nome, q) ||
                TextSearch.ContainsIgnoreDiacritics(m.Categoria, q));
        }

        foreach (var m in src) FilteredMenu.Add(m);
    }

    [RelayCommand]
    private void IncrementQty() => Quantity = Math.Min(99, Math.Max(1, Quantity) + 1);

    [RelayCommand]
    private void DecrementQty() => Quantity = Math.Max(1, Quantity - 1);

    // ── Carrinho ────────────────────────────────────────────────────────────────

    private bool ReadyForItem(MenuItem? item)
    {
        if (item == null) return false;
        if (!HasTarget)
        {
            OnNoTarget();
            return false;
        }

        return CanLaunchItems;
    }

    /// <summary>Clique no cartão. Produto com grupo obrigatório abre as opções antes.</summary>
    [RelayCommand]
    private void AddMenuItem(MenuItem? item)
    {
        if (!ReadyForItem(item)) return;
        if (item!.OptionGroups.Any(g => g.Opcoes.Count > 0 && g.EffectiveMin > 0))
        {
            AddWithOptions(item);
            return;
        }

        AddToCart(item, Math.Max(1, Quantity), null, null);
    }

    /// <summary>Botão "Opções"/"Observação" do cartão.</summary>
    [RelayCommand]
    private void AddMenuItemWithOptions(MenuItem? item)
    {
        if (ReadyForItem(item)) AddWithOptions(item!);
    }

    private void AddWithOptions(MenuItem item)
    {
        var picked = _dialogs.PickItemOptions(item);
        if (picked == null) return;
        var qty = picked.Qty > 1 ? picked.Qty : Math.Max(1, Quantity);
        AddToCart(item, qty, picked.Note, picked.Options);
    }

    private void AddToCart(MenuItem item, int qty, string? note, IReadOnlyList<ChosenOption>? options)
    {
        SelectedMenuItem = item;
        var cleanNote = string.IsNullOrWhiteSpace(note) ? null : note.Trim();
        var plain = cleanNote == null && options is not { Count: > 0 };

        var existing = plain
            ? CartLines.FirstOrDefault(l => l.MenuItemId != null && l.MenuItemId == item.Id && l.IsPlain)
            : null;
        if (existing != null)
            existing.Qtd = Math.Min(999, existing.Qtd + qty);
        else
            CartLines.Add(new CartLineViewModel(item, qty, options, cleanNote));

        Quantity = 1;
        RefreshCartTotals();
    }

    [RelayCommand]
    private void IncrementCartLine(CartLineViewModel? line)
    {
        if (line == null) return;
        line.Qtd = Math.Min(999, line.Qtd + 1);
        RefreshCartTotals();
    }

    [RelayCommand]
    private void DecrementCartLine(CartLineViewModel? line)
    {
        if (line == null) return;
        if (line.Qtd <= 1) CartLines.Remove(line);
        else line.Qtd -= 1;
        RefreshCartTotals();
    }

    [RelayCommand]
    private void RemoveCartLine(CartLineViewModel? line)
    {
        if (line == null) return;
        CartLines.Remove(line);
        RefreshCartTotals();
    }

    [RelayCommand]
    private void EditCartNote(CartLineViewModel? line)
    {
        if (line == null) return;
        var note = _dialogs.Prompt($"Observação para {line.Nome}:", "Observação do item", line.Note ?? "");
        if (note == null) return;
        line.Note = string.IsNullOrWhiteSpace(note) ? null : note.Trim();
    }

    [RelayCommand]
    private void ClearCart() => EmptyCart();

    protected void EmptyCart()
    {
        CartLines.Clear();
        RefreshCartTotals();
    }

    protected void RefreshCartTotals()
    {
        HasCart = CartLines.Count > 0;
        CartTotalText = CartLines.Sum(l => l.LineTotal).ToString("C", Pt);
        OnCartChanged();
    }

    /// <summary>Carrinho no formato que o servidor grava (mesa e comanda).</summary>
    protected static object[] CartPayload(IEnumerable<CartLineViewModel> lines) =>
        lines
            .Select(l => (object)new
            {
                lineId = l.LineId,
                id = l.MenuItemId,
                menuItemId = l.MenuItemId,
                nome = l.Nome,
                quantidade = l.Qtd,
                qtd = l.Qtd,
                preco = l.Preco,
                observacao = l.Note,
                opcoes = l.Options
                    .Select(o => new { grupo = o.Grupo, nome = o.Nome, preco = o.Preco, tipo = o.Tipo })
                    .ToArray(),
                imageUrl = l.ImageUrl,
            })
            .ToArray();

    protected static List<KitchenTicketLine> KitchenLines(IEnumerable<CartLineViewModel> lines) =>
        lines.Select(l => new KitchenTicketLine(l.Nome, l.Qtd, l.Detail)).ToList();

    // ── Itens já enviados ───────────────────────────────────────────────────────

    /// <summary>Monta <see cref="SentGroups"/> e <see cref="OrderLines"/> a partir dos pedidos (mais antigo primeiro).</summary>
    protected void ShowSentOrders(IEnumerable<GrillOrder> orders)
    {
        OrderLines.Clear();
        SentGroups.Clear();

        foreach (var o in orders)
        {
            var items = o.ParsedItems();
            // Pedidos com items[] vazio (após remoção) não devem virar linha fantasma "Pedido R$ 0,00"
            if (items.Count == 0)
                continue;

            var group = new List<MesaOrderLine>();
            foreach (var item in items)
            {
                var line = new MesaOrderLine
                {
                    OrderId = o.Id,
                    LineId = item.LineId,
                    Nome = string.IsNullOrWhiteSpace(item.Nome) ? "Item" : item.Nome,
                    Quantidade = item.EffectiveQty,
                    UnitPrice = item.Preco,
                    LineTotal = item.LineTotal,
                    Status = o.Status,
                    SortKey = o.CreatedAt ?? 0,
                    Note = MenuOptionRules.KitchenNote(item.Opcoes, item.Observacao),
                    Observacao = item.Observacao?.Trim(),
                };
                group.Add(line);
                OrderLines.Add(line);
            }
            SentGroups.Add(new SentOrderGroup(FormatOrderTime(o.CreatedAt), group));
        }
    }

    private static string FormatOrderTime(long? createdAt)
    {
        if (createdAt is not long ms || ms <= 0) return "";
        var dt = ms > 10_000_000_000L
            ? DateTimeOffset.FromUnixTimeMilliseconds(ms).LocalDateTime
            : DateTimeOffset.FromUnixTimeSeconds(ms).LocalDateTime;
        return dt.ToString("dd/MM/yyyy 'às' HH:mm", Pt);
    }
}
