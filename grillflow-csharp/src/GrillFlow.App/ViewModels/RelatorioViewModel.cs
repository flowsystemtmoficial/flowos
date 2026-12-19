using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Uma linha de relatório: título, detalhe e valor já formatados.</summary>
public sealed record RelatorioRow(string Title, string Detail, string Value);

public enum RelatorioKind
{
    VendasPeriodo,
    VendasPagamento,
    ItensVendidos,
    FluxoCaixa,
    PosicaoEstoque,
    VendasEntrega,
    Cupons,
    ItensConsumidos,
    ListaCompras,
    FranFaturamento,
    FranCanais,
}

/// <summary>
/// Tela genérica dos relatórios da gaveta: filtro de período, resumo e lista.
/// O tipo (<see cref="Kind"/>) define a fonte dos dados; "Posição de estoque" não usa período.
/// </summary>
public sealed partial class RelatorioViewModel : ViewModelBase
{
    private readonly GrillApiService _api;

    public RelatorioViewModel(GrillApiService api)
    {
        _api = api;
        var pt = new CultureInfo("pt-BR");
        var today = DateTime.Today;
        fromText = today.AddDays(-6).ToString("dd/MM/yyyy", pt);
        toText = today.ToString("dd/MM/yyyy", pt);
    }

    public ObservableCollection<RelatorioRow> Items { get; } = new();

    /// <summary>Opções do filtro de unidade (só nos relatórios da franquia): "Todas as unidades" + lojas.</summary>
    public ObservableCollection<FranchiseStore> UnitOptions { get; } = new();

    [ObservableProperty] private FranchiseStore? selectedUnit;

    public bool ShowUnitFilter => Kind is RelatorioKind.FranFaturamento or RelatorioKind.FranCanais;

    private const string AllUnitsSlug = "";

    [ObservableProperty] private string fromText;
    [ObservableProperty] private string toText;
    [ObservableProperty] private string summaryText = "";
    [ObservableProperty] private string title = "";
    [ObservableProperty] private string description = "";
    [ObservableProperty] private string emptyText = "Nenhum dado neste período.";

    public RelatorioKind Kind { get; private set; }

    /// <summary>Posição de estoque é uma foto de agora: sem filtro de datas.</summary>
    public bool ShowPeriod => Kind is not (RelatorioKind.PosicaoEstoque or RelatorioKind.ListaCompras);

    /// <summary>Itens vendidos só aceita "últimos N dias" no servidor, então a data final é ignorada.</summary>
    public bool ShowToDate => ShowPeriod && Kind != RelatorioKind.ItensVendidos;

    public bool IsEmpty => Items.Count == 0;

    public void Configure(RelatorioKind kind)
    {
        Kind = kind;
        (Title, Description, EmptyText) = kind switch
        {
            RelatorioKind.VendasPeriodo => ("Vendas por período",
                "Vendas fechadas por dia e modalidade (mesa, comanda, balcão e delivery).",
                "Nenhuma venda neste período."),
            RelatorioKind.VendasPagamento => ("Vendas por forma de pagamento",
                "Quanto foi recebido em cada forma de pagamento. Fiado fica de fora até ser pago.",
                "Nenhum recebimento neste período."),
            RelatorioKind.ItensVendidos => ("Itens vendidos",
                "Quantidade e receita por item, do mais vendido em receita ao menos vendido (até 50 itens), de \"De\" até hoje.",
                "Nenhum item vendido neste período."),
            RelatorioKind.FluxoCaixa => ("Fluxo de caixa",
                "Turnos de caixa abertos no período: troco inicial, vendas e saldo atual.",
                "Nenhum caixa aberto neste período."),
            RelatorioKind.VendasEntrega => ("Vendas por área de entrega",
                "Pedidos de delivery entregues, agrupados pela área (o bairro do endereço precisa bater com o nome da área cadastrada).",
                "Nenhuma entrega neste período."),
            RelatorioKind.Cupons => ("Cupons gerados",
                "Cupons cadastrados, com os usos e o desconto concedido nos pedidos do período.",
                "Nenhum cupom cadastrado."),
            RelatorioKind.ItensConsumidos => ("Itens consumidos",
                "Consumo de ingredientes no período, calculado pelas vendas e pela ficha técnica dos produtos.",
                "Nenhum consumo neste período. Confira se os produtos vendidos têm ficha técnica."),
            RelatorioKind.ListaCompras => ("Lista de compras",
                "Ingredientes com estoque abaixo do mínimo. A sugestão repõe até o dobro do estoque mínimo.",
                "Nenhum ingrediente abaixo do mínimo."),
            RelatorioKind.FranFaturamento => ("Faturamento da franquia",
                "Vendas fechadas de todas as unidades. Escolha uma unidade para ver o faturamento dia a dia.",
                "Nenhuma venda neste período."),
            RelatorioKind.FranCanais => ("Canais da franquia",
                "Faturamento por canal de venda (telefone, iFood...) e, nas vendas sem canal, por modalidade (mesa, comanda, balcão).",
                "Nenhuma venda neste período."),
            _ => ("Posição de estoque",
                "Estoque atual dos ingredientes e insumos, com valor pelo custo cadastrado.",
                "Nenhum ingrediente cadastrado."),
        };
        OnPropertyChanged(nameof(ShowPeriod));
        OnPropertyChanged(nameof(ShowToDate));
        OnPropertyChanged(nameof(ShowUnitFilter));
    }

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(SearchCoreAsync);

    [RelayCommand]
    private async Task SearchAsync() => await RunBusyAsync(SearchCoreAsync);

    private async Task SearchCoreAsync()
    {
        string from = "", to = "";
        if (ShowPeriod)
        {
            if (DriverSettlementRules.ValidateRange(FromText, ToText, out from, out to) is { } error)
            {
                ErrorMessage = error;
                return;
            }
        }

        var rows = new List<RelatorioRow>();
        string summary;
        switch (Kind)
        {
            case RelatorioKind.VendasPeriodo:
                (rows, summary) = await LoadSalesByPeriodAsync(from, to);
                break;
            case RelatorioKind.VendasPagamento:
                (rows, summary) = await LoadPaymentsAsync(from, to);
                break;
            case RelatorioKind.ItensVendidos:
                (rows, summary) = await LoadSoldItemsAsync(from);
                break;
            case RelatorioKind.FluxoCaixa:
                (rows, summary) = await LoadCashFlowAsync(from, to);
                break;
            case RelatorioKind.VendasEntrega:
                (rows, summary) = await LoadDeliveryAreasAsync(from, to);
                break;
            case RelatorioKind.Cupons:
                (rows, summary) = await LoadCouponsAsync(from, to);
                break;
            case RelatorioKind.ItensConsumidos:
                (rows, summary) = await LoadConsumedAsync(from, to);
                break;
            case RelatorioKind.ListaCompras:
                (rows, summary) = await LoadShoppingListAsync();
                break;
            case RelatorioKind.FranFaturamento:
                await EnsureUnitsAsync();
                (rows, summary) = await LoadFranchiseRevenueAsync(from, to);
                break;
            case RelatorioKind.FranCanais:
                await EnsureUnitsAsync();
                (rows, summary) = await LoadFranchiseChannelsAsync(from, to);
                break;
            default:
                (rows, summary) = await LoadStockPositionAsync();
                break;
        }

        Items.Clear();
        foreach (var r in rows) Items.Add(r);
        SummaryText = summary;
        OnPropertyChanged(nameof(IsEmpty));
    }

    /// <summary>Dias de hoje para trás até a data inicial (inclusive), no formato que o servidor espera.</summary>
    private static int DaysSince(string from)
    {
        var start = DateTime.Parse(from, CultureInfo.InvariantCulture).Date;
        return Math.Max(1, (DateTime.Today - start).Days + 1);
    }

    private async Task<(List<RelatorioRow>, string)> LoadSalesByPeriodAsync(string from, string to)
    {
        var start = DateTime.Parse(from, CultureInfo.InvariantCulture).Date;
        var end = DateTime.Parse(to, CultureInfo.InvariantCulture).Date;
        var data = (await _api.GetSalesByDayAsync(DaysSince(from)))
            .Where(r => r.DayDate is { } d && d >= start && d <= end)
            .ToList();

        var rows = data
            .OrderByDescending(r => r.DayDate)
            .ThenBy(r => r.ModalityText)
            .Select(r => new RelatorioRow(
                r.DayDate!.Value.ToString("dd/MM/yyyy (ddd)", new CultureInfo("pt-BR")),
                $"{r.ModalityText} · {r.Count} venda(s)",
                DriverSettlementRules.Money(r.Total)))
            .ToList();

        var total = data.Sum(r => r.Total);
        var count = data.Sum(r => r.Count);
        var ticket = count > 0 ? total / count : 0m;
        return (rows, $"{count} venda(s) · total {DriverSettlementRules.Money(total)} · ticket médio {DriverSettlementRules.Money(ticket)}");
    }

    private async Task<(List<RelatorioRow>, string)> LoadPaymentsAsync(string from, string to)
    {
        var report = await _api.GetPaymentsReportAsync(from, to);
        var rows = report.Rows
            .OrderByDescending(r => r.Total)
            .Select(r => new RelatorioRow(r.Method, $"{r.TypeText} · {r.Count} venda(s) · {r.PercentText}", r.TotalText))
            .ToList();
        return (rows, $"{report.Count} venda(s) · recebido {DriverSettlementRules.Money(report.Total)}");
    }

    private async Task<(List<RelatorioRow>, string)> LoadSoldItemsAsync(string from)
    {
        var data = await _api.GetSoldItemsAsync(DaysSince(from));
        var rows = data
            .Select(r => new RelatorioRow(r.ProductName, $"{r.Qty} unidade(s)", DriverSettlementRules.Money(r.Revenue)))
            .ToList();
        return (rows, $"{data.Count} item(ns) · {data.Sum(r => r.Qty)} unidade(s) · receita {DriverSettlementRules.Money(data.Sum(r => r.Revenue))}");
    }

    private async Task<(List<RelatorioRow>, string)> LoadCashFlowAsync(string from, string to)
    {
        var shifts = await _api.GetCaixaShiftsAsync(from, to);
        var rows = shifts
            .Select(s => new RelatorioRow(
                $"{s.OperatorText} · {s.StatusText}",
                $"Abertura {s.OpenedText} · Fechamento {s.ClosedText} · Troco {s.InitialText} · Vendas {s.SalesText}",
                s.BalanceText))
            .ToList();
        return (rows, $"{shifts.Count} turno(s) · vendas {DriverSettlementRules.Money(shifts.Sum(s => s.SalesTotal))} · saldo somado {DriverSettlementRules.Money(shifts.Sum(s => s.CurrentBalance))}");
    }

    private async Task<(List<RelatorioRow>, string)> LoadDeliveryAreasAsync(string from, string to)
    {
        var report = await _api.GetDeliveryAreasReportAsync(from, to);
        var rows = report.Rows
            .Select(r => new RelatorioRow(
                r.Area,
                $"{r.Orders} pedido(s) · ticket médio {DriverSettlementRules.Money(r.AvgTicket)} · taxas {DriverSettlementRules.Money(r.DeliveryFees)}",
                DriverSettlementRules.Money(r.Total)))
            .ToList();
        return (rows, $"{report.Orders} entrega(s) · total {DriverSettlementRules.Money(report.Total)}");
    }

    private async Task<(List<RelatorioRow>, string)> LoadCouponsAsync(string from, string to)
    {
        var list = await _api.GetCouponsReportAsync(from, to);
        var pt = new CultureInfo("pt-BR");
        var rows = list
            .OrderByDescending(c => c.PeriodUses)
            .ThenBy(c => c.Code)
            .Select(c =>
            {
                var value = string.Equals(c.Type, "percent", StringComparison.OrdinalIgnoreCase)
                    ? $"{c.Value.ToString("0.##", pt)}%"
                    : DriverSettlementRules.Money(c.Value);
                var limit = c.MaxUses is { } max ? $"{c.UsedCount} de {max} usos" : $"{c.UsedCount} uso(s) no total";
                var valid = DateTime.TryParse(c.ValidUntil, CultureInfo.InvariantCulture, DateTimeStyles.None, out var until)
                    ? $"válido até {until:dd/MM/yyyy}" : "sem validade";
                return new RelatorioRow(
                    $"{c.Code} · {value}{(c.Active ? "" : " (inativo)")}",
                    $"{limit} · {valid} · {c.PeriodUses} uso(s) no período",
                    DriverSettlementRules.Money(c.PeriodDiscount));
            })
            .ToList();
        return (rows, $"{list.Count} cupom(ns) · {list.Sum(c => c.PeriodUses)} uso(s) no período · desconto {DriverSettlementRules.Money(list.Sum(c => c.PeriodDiscount))}");
    }

    private async Task<(List<RelatorioRow>, string)> LoadConsumedAsync(string from, string to)
    {
        var list = await _api.GetConsumedItemsAsync(from, to);
        var rows = list
            .Select(i => new RelatorioRow(
                i.Name,
                string.Join(" · ", new[]
                {
                    string.IsNullOrWhiteSpace(i.GroupName) ? "Sem grupo" : i.GroupName,
                    i.UnitCost > 0 ? $"custo {DriverSettlementRules.Money(i.UnitCost)}/{i.Unit}" : "sem custo",
                }),
                $"{IngredientRules.Qty(i.Quantity)} {i.Unit} · {DriverSettlementRules.Money(i.TotalCost)}"))
            .ToList();
        return (rows, $"{list.Count} ingrediente(s) consumido(s) · custo estimado {DriverSettlementRules.Money(list.Sum(i => i.TotalCost))}");
    }

    private async Task<(List<RelatorioRow>, string)> LoadShoppingListAsync()
    {
        var needed = (await _api.GetIngredientsAsync())
            .Where(i => i.MinStock > 0 && i.CurrentStock < i.MinStock)
            .Select(i => (Item: i, Buy: i.MinStock * 2 - i.CurrentStock))
            .OrderBy(x => x.Item.Name, StringComparer.CurrentCultureIgnoreCase)
            .ToList();
        var rows = needed
            .Select(x => new RelatorioRow(
                x.Item.Name,
                $"{(string.IsNullOrWhiteSpace(x.Item.GroupName) ? "Sem grupo" : x.Item.GroupName)} · em estoque {x.Item.StockText} · mínimo {IngredientRules.Qty(x.Item.MinStock)} {x.Item.Unit}",
                $"comprar {IngredientRules.Qty(x.Buy)} {x.Item.Unit} · {DriverSettlementRules.Money(x.Buy * x.Item.Cost)}"))
            .ToList();
        return (rows, $"{needed.Count} ingrediente(s) para repor · custo estimado {DriverSettlementRules.Money(needed.Sum(x => x.Buy * x.Item.Cost))}");
    }

    private async Task EnsureUnitsAsync()
    {
        if (UnitOptions.Count > 0) return;
        var info = await _api.GetFranchiseAsync();
        UnitOptions.Add(new FranchiseStore { Slug = AllUnitsSlug, Name = "Todas as unidades" });
        foreach (var u in info.Units) UnitOptions.Add(u);
        SelectedUnit = UnitOptions[0];
    }

    private string? UnitFilter => string.IsNullOrEmpty(SelectedUnit?.Slug) ? null : SelectedUnit!.Slug;

    private async Task<(List<RelatorioRow>, string)> LoadFranchiseRevenueAsync(string from, string to)
    {
        var report = await _api.GetFranchiseRevenueAsync(from, to, UnitFilter);
        List<RelatorioRow> rows;
        if (UnitFilter is null)
        {
            rows = report.Units
                .Select(u => new RelatorioRow(
                    u.Name,
                    $"{u.Count} venda(s) · ticket médio {DriverSettlementRules.Money(u.AvgTicket)} · {u.SharePercent.ToString("0.#", new CultureInfo("pt-BR"))}% do total",
                    DriverSettlementRules.Money(u.Total)))
                .ToList();
        }
        else
        {
            var pt = new CultureInfo("pt-BR");
            rows = report.Days
                .Select(d => new RelatorioRow(
                    DateTime.TryParseExact(d.Day, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var day)
                        ? day.ToString("dd/MM/yyyy (ddd)", pt) : d.Day,
                    $"{d.Count} venda(s)",
                    DriverSettlementRules.Money(d.Total)))
                .ToList();
        }
        return (rows, $"{report.Count} venda(s) · faturamento {DriverSettlementRules.Money(report.Total)} · ticket médio {DriverSettlementRules.Money(report.AvgTicket)}");
    }

    private async Task<(List<RelatorioRow>, string)> LoadFranchiseChannelsAsync(string from, string to)
    {
        var report = await _api.GetFranchiseChannelsAsync(from, to, UnitFilter);
        var pt = new CultureInfo("pt-BR");
        var rows = report.Channels
            .Select(c => new RelatorioRow(
                c.Channel,
                $"{(c.IsChannel ? "Canal de venda" : "Modalidade")} · {c.Count} venda(s) · ticket médio {DriverSettlementRules.Money(c.AvgTicket)} · {c.SharePercent.ToString("0.#", pt)}%",
                DriverSettlementRules.Money(c.Total)))
            .ToList();
        return (rows, $"{report.Count} venda(s) · faturamento {DriverSettlementRules.Money(report.Total)}");
    }

    private async Task<(List<RelatorioRow>, string)> LoadStockPositionAsync()
    {
        var list = (await _api.GetIngredientsAsync()).OrderBy(i => i.Name, StringComparer.CurrentCultureIgnoreCase).ToList();
        var rows = list
            .Select(i => new RelatorioRow(
                i.Name,
                string.Join(" · ", new[]
                {
                    string.IsNullOrWhiteSpace(i.GroupName) ? "Sem grupo" : i.GroupName,
                    i.MinStock > 0 ? $"mínimo {IngredientRules.Qty(i.MinStock)} {i.Unit}" : null,
                    i.LevelText,
                }.Where(s => !string.IsNullOrWhiteSpace(s))),
                $"{i.StockText} · {DriverSettlementRules.Money(i.CurrentStock * i.Cost)}"))
            .ToList();
        var low = list.Count(i => i.IsLow);
        return (rows, $"{list.Count} ingrediente(s) · {low} com estoque baixo ou zerado · valor em estoque {DriverSettlementRules.Money(list.Sum(i => i.CurrentStock * i.Cost))}");
    }
}
