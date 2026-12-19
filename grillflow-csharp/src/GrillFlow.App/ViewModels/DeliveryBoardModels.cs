using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using GrillFlow.Core.Models;

namespace GrillFlow.App.ViewModels;

/// <summary>Card de um pedido no quadro. É recriado a cada recarga; a seleção é restaurada pelo id.</summary>
public sealed partial class DeliveryCardViewModel : ObservableObject
{
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    public DeliveryCardViewModel(DeliveryOrder order, DateTimeOffset now)
    {
        Order = order;
        Kind = order.Kind;
        Number = order.DisplayNumber;
        Title = string.IsNullOrWhiteSpace(order.CustomerName) ? "Sem nome" : order.CustomerName;
        AddressLine = order.Kind == DeliveryKind.Delivery ? (order.Address ?? "") : "";
        TotalText = order.EffectiveTotal.ToString("C", Pt);
        PaymentText = string.IsNullOrWhiteSpace(order.PaymentMethodName) ? "" : order.PaymentMethodName!;
        DriverName = order.DriverName ?? "";
        ChannelText = string.IsNullOrWhiteSpace(order.SalesChannelName)
            ? ""
            : string.IsNullOrWhiteSpace(order.ExternalOrderNumber)
                ? order.SalesChannelName!
                : $"{order.SalesChannelName} · nº {order.ExternalOrderNumber}";
        ItemsSummary = BuildItemsSummary(order);
        AgeText = BuildAge(order.CreatedAt, now);

        var status = order.StatusKey;
        NextStatus = DeliveryStatus.Next(status, order.Kind);
        NextLabel = DeliveryStatus.NextActionLabel(status, order.Kind);
        CanCancel = DeliveryStatus.CanCancel(status);
    }

    public DeliveryOrder Order { get; }
    public DeliveryKind Kind { get; }
    public string Id => Order.Id;
    public string Number { get; }
    public string Title { get; }
    public string AddressLine { get; }
    public string TotalText { get; }
    public string PaymentText { get; }
    public string DriverName { get; }

    /// <summary>Canal de venda do pedido ("iFood · nº 4521"); vazio em pedidos antigos.</summary>
    public string ChannelText { get; }
    public bool HasChannel => ChannelText.Length > 0;
    public string ItemsSummary { get; }
    public string AgeText { get; }
    public string? NextStatus { get; }
    public string NextLabel { get; }
    public bool CanCancel { get; }

    public bool HasNext => NextStatus != null;
    public bool HasAddress => AddressLine.Length > 0;
    public bool HasDriver => DriverName.Length > 0;
    public bool HasPayment => PaymentText.Length > 0;
    public string KindLabel => DeliveryStatus.KindLabel(Kind);

    public string KindGlyph => Kind switch
    {
        DeliveryKind.Balcao => "▣",
        DeliveryKind.Ficha => "☰",
        _ => "➤",
    };

    public string KindHex => Kind switch
    {
        DeliveryKind.Balcao => "#FFFFB300",
        DeliveryKind.Ficha => "#FFAB6CFF",
        _ => "#FFE91E63",
    };

    [ObservableProperty]
    private bool isSelected;

    /// <summary>Primeiros itens do pedido ("2× X-Bacon, 1× Suco"); vazio se o pedido não trouxe itens.</summary>
    private static string BuildItemsSummary(DeliveryOrder order)
    {
        var items = order.ParsedItems();
        if (items.Count == 0) return "";
        var parts = items.Take(3).Select(i => $"{i.EffectiveQty}× {i.Nome}");
        var text = string.Join(", ", parts);
        return items.Count > 3 ? $"{text} +{items.Count - 3}" : text;
    }

    private static string BuildAge(long? createdAtMs, DateTimeOffset now)
    {
        if (createdAtMs is not long ms || ms <= 0) return "";
        var elapsed = now - DateTimeOffset.FromUnixTimeMilliseconds(ms);
        if (elapsed.TotalMinutes < 1) return "agora";
        if (elapsed.TotalHours < 1) return $"{(int)elapsed.TotalMinutes} min";
        if (elapsed.TotalDays < 1) return $"{(int)elapsed.TotalHours} h";
        return $"{(int)elapsed.TotalDays} d";
    }
}

/// <summary>Coluna do quadro (Cozinha, Aguardando Entrega…). Na aba Cancelados há uma coluna única.</summary>
public sealed partial class DeliveryColumnViewModel : ObservableObject
{
    private bool _updatingSelection;

    public DeliveryColumnViewModel(string title, string accentHex, DeliveryColumn? column)
    {
        Title = title;
        AccentHex = accentHex;
        Column = column;
    }

    public string Title { get; }
    public string AccentHex { get; }
    public DeliveryColumn? Column { get; }
    public ObservableCollection<DeliveryCardViewModel> Orders { get; } = new();

    public int Count => Orders.Count;
    public bool IsEmpty => Orders.Count == 0;

    /// <summary>Checkbox do cabeçalho: marca/desmarca todos os cards da coluna.</summary>
    [ObservableProperty]
    private bool isAllSelected;

    partial void OnIsAllSelectedChanged(bool value)
    {
        if (_updatingSelection) return;
        foreach (var card in Orders) card.IsSelected = value;
    }

    public void SetCards(IEnumerable<DeliveryCardViewModel> cards)
    {
        foreach (var old in Orders) old.PropertyChanged -= OnCardChanged;
        Orders.Clear();
        foreach (var card in cards)
        {
            card.PropertyChanged += OnCardChanged;
            Orders.Add(card);
        }

        OnPropertyChanged(nameof(Count));
        OnPropertyChanged(nameof(IsEmpty));
        SyncHeaderCheckbox();
    }

    private void OnCardChanged(object? sender, System.ComponentModel.PropertyChangedEventArgs e)
    {
        if (e.PropertyName == nameof(DeliveryCardViewModel.IsSelected)) SyncHeaderCheckbox();
    }

    private void SyncHeaderCheckbox()
    {
        _updatingSelection = true;
        IsAllSelected = Orders.Count > 0 && Orders.All(c => c.IsSelected);
        _updatingSelection = false;
    }
}
