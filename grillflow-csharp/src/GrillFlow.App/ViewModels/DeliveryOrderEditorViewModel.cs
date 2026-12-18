using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Dados com que o editor de pedido é aberto.</summary>
public sealed record DeliveryEditorContext(
    DeliveryKind Kind,
    IReadOnlyList<MenuItem> Menu,
    IReadOnlyList<Comanda> Comandas,
    Customer? Customer = null,
    string? PrefillName = null,
    string? PrefillPhone = null);

public sealed record KindOption(DeliveryKind Kind, string Label);

public sealed partial class EditorLineViewModel : ObservableObject
{
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    public EditorLineViewModel(MenuItem item)
    {
        MenuItemId = string.IsNullOrWhiteSpace(item.Id) ? null : item.Id;
        Nome = item.Nome;
        Preco = item.Preco;
    }

    public string? MenuItemId { get; }
    public string Nome { get; }
    public decimal Preco { get; }
    public string PriceText => Preco.ToString("C", Pt);
    public string LineTotalText => (Preco * Qtd).ToString("C", Pt);

    [ObservableProperty]
    private int qtd = 1;

    partial void OnQtdChanged(int value) => OnPropertyChanged(nameof(LineTotalText));
}

public sealed partial class DeliveryOrderEditorViewModel : ObservableObject
{
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");
    private const int MenuSuggestionLimit = 8;

    private readonly IReadOnlyList<MenuItem> _menu;

    public DeliveryOrderEditorViewModel(DeliveryEditorContext context)
    {
        _menu = context.Menu.Where(m => m.Ativo).OrderBy(m => m.Nome).ToList();
        Comandas = context.Comandas.Where(c => c.IsOpen).OrderBy(c => c.ComandaNumber).ToList();
        selectedKind = context.Kind;

        if (context.Customer is { } c)
        {
            customerId = string.IsNullOrWhiteSpace(c.Id) ? null : c.Id;
            customerName = c.Name;
            customerPhone = c.Phone ?? "";
            address = c.Address ?? "";
        }
        else
        {
            customerName = context.PrefillName ?? "";
            customerPhone = context.PrefillPhone ?? "";
        }

        Lines.CollectionChanged += (_, _) => RefreshTotals();
        RefreshSuggestions();
    }

    public IReadOnlyList<KindOption> Kinds { get; } =
    [
        new(DeliveryKind.Delivery, "Delivery"),
        new(DeliveryKind.Balcao, "Balcão"),
        new(DeliveryKind.Ficha, "Atendimento por ficha"),
    ];

    public IReadOnlyList<Comanda> Comandas { get; }
    public ObservableCollection<EditorLineViewModel> Lines { get; } = new();
    public ObservableCollection<MenuItem> Suggestions { get; } = new();

    private string? customerId;

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsDelivery), nameof(IsFicha), nameof(ShowCustomer), nameof(Title), nameof(TotalText))]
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

    [ObservableProperty]
    private string notes = "";

    [ObservableProperty]
    private Comanda? selectedComanda;

    [ObservableProperty]
    private string menuSearch = "";

    [ObservableProperty]
    private string? errorMessage;

    public bool IsDelivery => SelectedKind == DeliveryKind.Delivery;
    public bool IsFicha => SelectedKind == DeliveryKind.Ficha;
    public bool ShowCustomer => SelectedKind != DeliveryKind.Ficha;

    public string Title => SelectedKind switch
    {
        DeliveryKind.Balcao => "Venda de balcão",
        DeliveryKind.Ficha => "Atendimento por ficha",
        _ => "Novo pedido de delivery",
    };

    public string SubtotalText => Subtotal.ToString("C", Pt);
    public string TotalText => (Subtotal + (IsDelivery ? DeliveryFee : 0m)).ToString("C", Pt);

    private decimal Subtotal => Lines.Sum(l => l.Preco * l.Qtd);
    private decimal DeliveryFee => TryParseMoney(DeliveryFeeText, out var fee) ? fee : 0m;

    partial void OnMenuSearchChanged(string value) => RefreshSuggestions();

    partial void OnDeliveryFeeTextChanged(string value) => RefreshTotals();

    private void RefreshTotals()
    {
        OnPropertyChanged(nameof(SubtotalText));
        OnPropertyChanged(nameof(TotalText));
    }

    private void RefreshSuggestions()
    {
        var q = MenuSearch?.Trim() ?? "";
        IEnumerable<MenuItem> src = _menu;
        if (q.Length > 0)
        {
            src = _menu.Where(m =>
                TextSearch.ContainsIgnoreDiacritics(m.Nome, q) ||
                TextSearch.ContainsIgnoreDiacritics(m.Categoria, q));
        }

        Suggestions.Clear();
        foreach (var m in src.Take(MenuSuggestionLimit)) Suggestions.Add(m);
    }

    [RelayCommand]
    private void AddItem(MenuItem? item)
    {
        if (item == null) return;
        var existing = Lines.FirstOrDefault(l => l.MenuItemId != null && l.MenuItemId == item.Id);
        if (existing != null)
        {
            existing.Qtd = Math.Min(99, existing.Qtd + 1);
            RefreshTotals();
            return;
        }

        var line = new EditorLineViewModel(item);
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

    /// <summary>Valida e monta o pedido. Em caso de erro, preenche <see cref="ErrorMessage"/> e devolve null.</summary>
    public DeliveryCreateRequest? TryBuild()
    {
        ErrorMessage = null;

        if (IsDelivery && !TryParseMoney(DeliveryFeeText, out _))
        {
            ErrorMessage = "Taxa de entrega inválida.";
            return null;
        }

        var request = new DeliveryCreateRequest(
            SelectedKind,
            Lines.Select(l => new DeliveryLineInput(l.MenuItemId, l.Nome, l.Preco, l.Qtd)).ToList(),
            CustomerId: ShowCustomer ? customerId : null,
            CustomerName: ShowCustomer ? CustomerName : SelectedComanda?.DisplayName,
            CustomerPhone: ShowCustomer ? CustomerPhone : null,
            Address: Address,
            ComandaId: IsFicha ? SelectedComanda?.Id : null,
            DeliveryFee: DeliveryFee,
            DriverName: IsDelivery ? DriverName : null,
            Notes: Notes);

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
