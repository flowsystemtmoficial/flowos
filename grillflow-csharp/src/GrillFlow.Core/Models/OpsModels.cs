using System.Text.Json.Serialization;
using GrillFlow.Core.Services;

namespace GrillFlow.Core.Models;

public sealed class CaixaSession
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("status")]
    public string Status { get; set; } = "";

    [JsonPropertyName("openingBalance")]
    public decimal OpeningBalance { get; set; }

    /// <summary>API toConvex: initial_balance → initialBalance.</summary>
    [JsonPropertyName("initialBalance")]
    public decimal InitialBalanceAlias
    {
        get => OpeningBalance;
        set
        {
            if (value != 0 || OpeningBalance == 0)
                OpeningBalance = value;
        }
    }

    [JsonPropertyName("currentBalance")]
    public decimal CurrentBalance { get; set; }

    [JsonPropertyName("openedAt")]
    public long? OpenedAt { get; set; }

    [JsonPropertyName("closedAt")]
    public long? ClosedAt { get; set; }

    [JsonPropertyName("openedBy")]
    public string? OpenedBy { get; set; }

    [JsonPropertyName("openingNotes")]
    public string? OpeningNotes { get; set; }

    /// <summary>Dinheiro do caixa anterior no momento da abertura (gravado pelo servidor).</summary>
    [JsonPropertyName("previousBalance")]
    public decimal? PreviousBalance { get; set; }

    /// <summary>Valor de abertura − caixa anterior.</summary>
    [JsonPropertyName("openingDifference")]
    public decimal? OpeningDifference { get; set; }

    /// <summary>Conferência do fechamento, por forma de pagamento.</summary>
    [JsonPropertyName("closingCounted")]
    public List<CaixaCountedPayment>? ClosingCounted { get; set; }

    /// <summary>O que ficou na gaveta ao fechar: o dinheiro contado; sem contagem, o saldo do sistema.</summary>
    [JsonIgnore]
    public decimal DrawerBalance =>
        ClosingCounted?.FirstOrDefault(c => string.Equals(c.Method, CaixaClosingDraft.CashLabel, StringComparison.OrdinalIgnoreCase))?.Amount
        ?? CurrentBalance;

    /// <summary>Só vem em grill:caixa:listOpen: a frente aberta pelo operador logado.</summary>
    [JsonPropertyName("isMine")]
    public bool IsMine { get; set; }

    public bool IsOpen => string.Equals(Status, "aberto", StringComparison.OrdinalIgnoreCase);
}

public sealed class CaixaMovement
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("type")]
    public string Type { get; set; } = "";

    [JsonPropertyName("amount")]
    public decimal Amount { get; set; }

    [JsonPropertyName("description")]
    public string? Description { get; set; }

    [JsonPropertyName("createdAt")]
    public long? CreatedAt { get; set; }
}

public sealed class Comanda
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("comandaNumber")]
    public int ComandaNumber { get; set; }

    [JsonPropertyName("status")]
    public string Status { get; set; } = "";

    [JsonPropertyName("total")]
    public decimal TotalAlias { get; set; }

    [JsonPropertyName("currentTotal")]
    public decimal CurrentTotal { get; set; }

    [JsonIgnore]
    public decimal Total
    {
        get => CurrentTotal != 0 ? CurrentTotal : TotalAlias;
        set => CurrentTotal = value;
    }

    [JsonPropertyName("customerName")]
    public string? CustomerName { get; set; }

    [JsonIgnore]
    public bool IsOpen =>
        string.IsNullOrWhiteSpace(Status) ||
        string.Equals(Status, "aberta", StringComparison.OrdinalIgnoreCase) ||
        string.Equals(Status, "open", StringComparison.OrdinalIgnoreCase);

    [JsonIgnore]
    public string DisplayName =>
        string.IsNullOrWhiteSpace(CustomerName) ? "Sem nome" : CustomerName!;

    [JsonIgnore]
    public string StatusLabel => IsOpen ? "ABERTA" : "FECHADA";

    /// <summary>Mesa para onde o pedido é levado; a comanda não ocupa a mesa.</summary>
    [JsonPropertyName("tableNumber")]
    public int? TableNumber { get; set; }

    /// <summary>"Comanda 12 · João · Mesa 4".</summary>
    [JsonIgnore]
    public string Title => Describe(" · ");

    /// <summary>Como <see cref="Title"/>, só com caracteres que a impressora térmica tem.</summary>
    [JsonIgnore]
    public string PrintTitle => Describe(" - ");

    private string Describe(string separator) => string.Join(separator, new[]
    {
        $"Comanda {ComandaNumber}",
        CustomerName?.Trim(),
        TableNumber is int table ? $"Mesa {table}" : null,
    }.Where(p => !string.IsNullOrWhiteSpace(p)));
}

public sealed class DeliveryOrder
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("customerName")]
    public string CustomerName { get; set; } = "";

    /// <summary>O servidor devolve customerPhone; "phone" fica só como alias de payloads antigos.</summary>
    [JsonPropertyName("customerPhone")]
    public string? CustomerPhone { get; set; }

    [JsonPropertyName("phone")]
    public string? Phone
    {
        get => CustomerPhone;
        set
        {
            if (string.IsNullOrWhiteSpace(CustomerPhone)) CustomerPhone = value;
        }
    }

    [JsonPropertyName("address")]
    public string? Address { get; set; }

    [JsonPropertyName("status")]
    public string Status { get; set; } = DeliveryStatus.Preparando;

    [JsonPropertyName("total")]
    public decimal Total { get; set; }

    [JsonPropertyName("subtotal")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleDecimalConverter))]
    public decimal Subtotal { get; set; }

    [JsonPropertyName("deliveryFee")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleDecimalConverter))]
    public decimal DeliveryFee { get; set; }

    [JsonPropertyName("surcharge")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleDecimalConverter))]
    public decimal Surcharge { get; set; }

    [JsonPropertyName("discount")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleDecimalConverter))]
    public decimal Discount { get; set; }

    [JsonPropertyName("deliveryNotes")]
    public string? DeliveryNotes { get; set; }

    [JsonPropertyName("notes")]
    public string? Notes { get; set; }

    [JsonPropertyName("orderNumber")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleNullableIntConverter))]
    public int? OrderNumber { get; set; }

    /// <summary>delivery, balcao ou ficha. Pedidos antigos não têm o campo e contam como delivery.</summary>
    [JsonPropertyName("orderType")]
    public string? OrderType { get; set; }

    [JsonPropertyName("comandaId")]
    public string? ComandaId { get; set; }

    [JsonPropertyName("driverName")]
    public string? DriverName { get; set; }

    [JsonPropertyName("paymentMethodName")]
    public string? PaymentMethodName { get; set; }

    [JsonPropertyName("paymentMethodId")]
    public string? PaymentMethodId { get; set; }

    [JsonPropertyName("paymentType")]
    public string? PaymentType { get; set; }

    /// <summary>Troco pedido pelo cliente ("troco para R$ 50"), se pagar em dinheiro.</summary>
    [JsonPropertyName("changeFor")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleNullableDecimalConverter))]
    public decimal? ChangeFor { get; set; }

    /// <summary>Canal de venda do pedido (Via telefone, iFood...), escolhido na tela de novo pedido.</summary>
    [JsonPropertyName("salesChannelName")]
    public string? SalesChannelName { get; set; }

    /// <summary>Número do pedido no canal externo (ex.: código do iFood).</summary>
    [JsonPropertyName("externalOrderNumber")]
    public string? ExternalOrderNumber { get; set; }

    /// <summary>A forma de pagamento já foi escolhida ao lançar o pedido (não precisa perguntar na entrega).</summary>
    [JsonIgnore]
    public bool HasChosenPayment =>
        !string.IsNullOrWhiteSpace(PaymentMethodId)
        || !string.IsNullOrWhiteSpace(PaymentType)
        || !string.IsNullOrWhiteSpace(PaymentMethodName);

    /// <summary>Bruto do servidor (array, texto JSON ou ausente); use <see cref="ParsedItems"/>.</summary>
    [JsonPropertyName("items")]
    public System.Text.Json.JsonElement Items { get; set; }

    [JsonPropertyName("createdAt")]
    public long? CreatedAt { get; set; }

    [JsonPropertyName("updatedAt")]
    public long? UpdatedAt { get; set; }

    [JsonIgnore]
    public DeliveryKind Kind => DeliveryStatus.KindOf(OrderType);

    /// <summary>Status já normalizado (valores legados como "pendente" viram "preparando").</summary>
    [JsonIgnore]
    public string StatusKey => DeliveryStatus.Normalize(Status);

    [JsonIgnore]
    public DeliveryColumn? Column => DeliveryStatus.ColumnOf(Status);

    /// <summary>"#1218"; pedidos sem número (anteriores ao quadro) mostram o início do id.</summary>
    [JsonIgnore]
    public string DisplayNumber =>
        OrderNumber is > 0 ? $"#{OrderNumber}" : (Id.Length >= 4 ? $"#{Id[..4].ToUpperInvariant()}" : "#—");

    [JsonIgnore]
    public decimal EffectiveTotal => Total != 0 ? Total : Subtotal + DeliveryFee + Surcharge - Discount;

    public IReadOnlyList<OrderLineItem> ParsedItems() => GrillOrder.ParseItems(Items);

    /// <summary>Mesma regra da busca do servidor: número, cliente, endereço ou telefone.</summary>
    public bool Matches(string? search)
    {
        var term = search?.Trim();
        if (string.IsNullOrEmpty(term)) return true;

        if (term.TrimStart('#') is { Length: > 0 } number
            && number.All(char.IsDigit)
            && OrderNumber is int n
            && n.ToString() == number.TrimStart('0'))
            return true;

        if (TextSearch.ContainsIgnoreDiacritics(CustomerName, term)) return true;
        if (TextSearch.ContainsIgnoreDiacritics(Address ?? "", term)) return true;

        var digits = new string(term.Where(char.IsDigit).ToArray());
        if (digits.Length >= 3)
        {
            var phoneDigits = new string((CustomerPhone ?? "").Where(char.IsDigit).ToArray());
            if (phoneDigits.Contains(digits, StringComparison.Ordinal)) return true;
        }

        return false;
    }
}

public sealed class Employee
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("nome")]
    public string Name { get; set; } = "";

    [JsonPropertyName("cargo")]
    public string Role { get; set; } = "Garçom";

    [JsonPropertyName("ativo")]
    public bool Active { get; set; } = true;

    [JsonPropertyName("avatarUrl")]
    public string? AvatarUrl { get; set; }

    [JsonPropertyName("corCargo")]
    public string? CorCargo { get; set; }

    /// <summary>Login do colaborador (só vem para administradores).</summary>
    [JsonPropertyName("email")]
    public string? Email { get; set; }

    [JsonPropertyName("username")]
    public string? Username { get; set; }

    /// <summary>Login como vem na linha do cadastro (usuários sem acesso de administrador).</summary>
    [JsonPropertyName("loginEmail")]
    public string? LoginEmail { get; set; }

    [JsonPropertyName("hasAccount")]
    public bool HasAccount { get; set; }

    /// <summary>Módulos liberados para este usuário; null = padrão do cargo.</summary>
    [JsonPropertyName("permissions")]
    public List<string>? Permissions { get; set; }

    public string EmailText => string.IsNullOrWhiteSpace(Email) ? "— sem login —" : Email!;
}

public sealed class FinanceData
{
    [JsonPropertyName("revenue")]
    public decimal Revenue { get; set; }

    [JsonPropertyName("expenses")]
    public decimal Expenses { get; set; }

    [JsonPropertyName("profit")]
    public decimal Profit { get; set; }

    [JsonPropertyName("transactions")]
    public List<FinanceTransaction> Transactions { get; set; } = [];
}

/// <summary>Resumo estratégico do dia (grill:getStrategicData).</summary>
public sealed class StrategicData
{
    [JsonPropertyName("totalRevenue")]
    public decimal TotalRevenue { get; set; }

    [JsonPropertyName("ticketMedio")]
    public decimal TicketMedio { get; set; }

    [JsonPropertyName("customersServed")]
    public int CustomersServed { get; set; }

    [JsonPropertyName("salesByHour")]
    public List<double> SalesByHour { get; set; } = [];

    [JsonPropertyName("categories")]
    public StrategicCategories? Categories { get; set; }
}

public sealed class StrategicCategories
{
    [JsonPropertyName("carnes")]
    public decimal Carnes { get; set; }

    [JsonPropertyName("bebidas")]
    public decimal Bebidas { get; set; }

    [JsonPropertyName("extras")]
    public decimal Extras { get; set; }
}

public sealed class ProductRankRow
{
    [JsonPropertyName("product_name")]
    public string ProductName { get; set; } = "";

    [JsonPropertyName("qty")]
    public int Qty { get; set; }

    [JsonPropertyName("revenue")]
    public decimal Revenue { get; set; }
}

public sealed class EmployeeFeeRow
{
    [JsonPropertyName("closed_by")]
    public string ClosedBy { get; set; } = "";

    [JsonPropertyName("sales_count")]
    public int SalesCount { get; set; }

    [JsonPropertyName("total")]
    public decimal Total { get; set; }
}

public sealed class SalesMapCell
{
    [JsonPropertyName("hour")]
    public int Hour { get; set; }

    [JsonPropertyName("dow")]
    public int Dow { get; set; }

    [JsonPropertyName("count")]
    public int Count { get; set; }

    [JsonPropertyName("total")]
    public decimal Total { get; set; }
}

public sealed class FinanceTransaction
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("type")]
    public string Type { get; set; } = "";

    [JsonPropertyName("amount")]
    public decimal Amount { get; set; }

    [JsonPropertyName("description")]
    public string? Description { get; set; }

    [JsonPropertyName("createdAt")]
    public long? CreatedAt { get; set; }
}

public sealed class AccountReceivable
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("customerName")]
    public string CustomerName { get; set; } = "";

    [JsonPropertyName("amount")]
    public decimal Amount { get; set; }

    [JsonPropertyName("paidAmount")]
    public decimal PaidAmount { get; set; }

    [JsonPropertyName("status")]
    public string Status { get; set; } = "open";

    [JsonPropertyName("dueDate")]
    public long? DueDate { get; set; }
}

public sealed class Customer
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("name")]
    public string Name { get; set; } = "";

    [JsonPropertyName("phone")]
    public string? Phone { get; set; }

    [JsonPropertyName("email")]
    public string? Email { get; set; }

    [JsonPropertyName("address")]
    public string? Address { get; set; }

    /// <summary>Observação fixa do cliente (ex.: "Muito molho!"), exibida no cartão e levada ao pedido.</summary>
    [JsonPropertyName("notes")]
    public string? Notes { get; set; }

    [JsonPropertyName("document")]
    public string? Document { get; set; }

    [JsonPropertyName("addresses")]
    public List<CustomerAddress>? Addresses { get; set; }

    /// <summary>Endereços do cliente; cliente antigo (só texto em <see cref="Address"/>) vira um endereço único.</summary>
    [JsonIgnore]
    public IReadOnlyList<CustomerAddress> AllAddresses
    {
        get
        {
            if (Addresses is { Count: > 0 }) return Addresses;
            return string.IsNullOrWhiteSpace(Address)
                ? []
                : [new CustomerAddress { Street = Address.Trim() }];
        }
    }
}

/// <summary>Um endereço de entrega do cliente (campos do cadastro; o pedido leva só o texto de <see cref="Display"/>).</summary>
public sealed class CustomerAddress
{
    [JsonPropertyName("street")]
    public string Street { get; set; } = "";

    [JsonPropertyName("number")]
    public string? Number { get; set; }

    [JsonPropertyName("complement")]
    public string? Complement { get; set; }

    [JsonPropertyName("neighborhood")]
    public string? Neighborhood { get; set; }

    [JsonPropertyName("city")]
    public string? City { get; set; }

    [JsonPropertyName("reference")]
    public string? Reference { get; set; }

    /// <summary>"Rua das Flores, 120 - apto 3 - Centro - Canoas" (igual ao texto que o servidor monta).</summary>
    [JsonIgnore]
    public string Display
    {
        get
        {
            var first = string.Join(", ", new[] { Street, Number }.Select(Clean).Where(s => s.Length > 0));
            return string.Join(" - ",
                new[] { first, Clean(Complement), Clean(Neighborhood), Clean(City) }.Where(s => s.Length > 0));
        }
    }

    /// <summary>Mensagem do primeiro problema, ou null se o endereço está completo.</summary>
    public string? Validate()
    {
        if (string.IsNullOrWhiteSpace(Street)) return "Informe o endereço.";
        if (string.IsNullOrWhiteSpace(Number)) return "Informe o número do endereço (ou S/N).";
        if (string.IsNullOrWhiteSpace(Neighborhood)) return "Informe o bairro.";
        if (string.IsNullOrWhiteSpace(City)) return "Informe a cidade.";
        return null;
    }

    private static string Clean(string? s) => (s ?? "").Trim();
}

/// <summary>Canal de venda cadastrado pelo restaurante (Via telefone, iFood, Rappi...).</summary>
public sealed class SalesChannel
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("id")]
    public string? IdAlias
    {
        get => null;
        set
        {
            if (!string.IsNullOrWhiteSpace(value) && string.IsNullOrWhiteSpace(Id)) Id = value;
        }
    }

    [JsonPropertyName("name")]
    public string Name { get; set; } = "";

    [JsonPropertyName("active")]
    public bool Active { get; set; } = true;
}

/// <summary>Entregador cadastrado pelo restaurante.</summary>
public sealed class Driver
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("name")]
    public string Name { get; set; } = "";

    [JsonPropertyName("active")]
    public bool Active { get; set; } = true;
}

public sealed class PaymentMethod
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("name")]
    public string Name { get; set; } = "";

    [JsonPropertyName("type")]
    public string Type { get; set; } = "other";

    [JsonPropertyName("active")]
    public bool Active { get; set; } = true;

    [JsonPropertyName("sortOrder")]
    public int SortOrder { get; set; }

    /// <summary>Taxa da operadora/maquininha, em %.</summary>
    [JsonPropertyName("feePercent")] public decimal FeePercent { get; set; }

    [JsonPropertyName("receiveDays")] public int ReceiveDays { get; set; }

    [JsonPropertyName("bankAccountId")] public string? BankAccountId { get; set; }

    [JsonPropertyName("bankAccountName")] public string? BankAccountName { get; set; }

    /// <summary>Valor gravado; nulo (cadastro antigo, ou rota de sync com SELECT *) = padrão do tipo.</summary>
    [JsonPropertyName("allowsChange")] public bool? AllowsChangeSetting { get; set; }

    [JsonIgnore]
    public bool AllowsChange
    {
        get => AllowsChangeSetting ?? string.Equals(Type, "cash", StringComparison.OrdinalIgnoreCase);
        set => AllowsChangeSetting = value;
    }

    [JsonIgnore] public string ChangeText => AllowsChange ? "Com troco" : "Sem troco";

    [JsonIgnore] public string FeeText => FeePercent == 0 ? "—" : $"{FeePercent:0.##}%".Replace('.', ',');

    [JsonIgnore]
    public string ReceiveText
    {
        get
        {
            var when = ReceiveDays <= 0 ? "No ato" : $"{ReceiveDays} dia{(ReceiveDays == 1 ? "" : "s")}";
            return string.IsNullOrWhiteSpace(BankAccountName) ? when : $"{when} · {BankAccountName}";
        }
    }

    /// <summary>Posição (1..n) na lista, só para exibição na tela de cadastro.</summary>
    [JsonIgnore] public int Position { get; set; }

    public string TypeText => PaymentTypes.Label(Type);

    public bool IsOnCredit =>
        string.Equals(Type, "credit_account", StringComparison.OrdinalIgnoreCase);
}

public sealed class Sector
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("name")]
    public string Name { get; set; } = "";
}

public sealed class PdvConfig
{
    [JsonPropertyName("serviceFeePercent")]
    public decimal ServiceFeePercent { get; set; }

    [JsonPropertyName("serviceFeeEnabled")]
    public bool ServiceFeeEnabled { get; set; } = true;

    [JsonPropertyName("tableCount")]
    public int TableCount { get; set; } = 12;

    [JsonPropertyName("tableNumbers")]
    public List<int> TableNumbers { get; set; } = [];

    [JsonPropertyName("deliveryEnabled")]
    public bool DeliveryEnabled { get; set; } = true;

    [JsonPropertyName("paymentMethods")]
    public List<PaymentMethod> PaymentMethods { get; set; } = [];

    [JsonPropertyName("sectors")]
    public List<Sector> Sectors { get; set; } = [];
}

public sealed class SubscriptionInfo
{
    [JsonPropertyName("_id")]
    public string? Id { get; set; }

    [JsonPropertyName("status")]
    public string Status { get; set; } = "inactive";

    [JsonPropertyName("isBlocked")]
    public bool IsBlocked { get; set; }

    [JsonPropertyName("hasPendingInvoice")]
    public bool HasPendingInvoice { get; set; }

    [JsonPropertyName("isFirstAccess")]
    public bool IsFirstAccess { get; set; }

    [JsonPropertyName("daysOverdue")]
    public int DaysOverdue { get; set; }
}

public sealed class InvoiceDto
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("status")]
    public string Status { get; set; } = "";

    [JsonPropertyName("amount")]
    public decimal Amount { get; set; }

    [JsonPropertyName("dueDate")]
    public long? DueDate { get; set; }

    [JsonPropertyName("qrCode")]
    public string? QrCode { get; set; }

    [JsonPropertyName("qrCodeBase64")]
    public string? QrCodeBase64 { get; set; }
}

public sealed class SyncConflict
{
    public string ClientMutationId { get; set; } = "";
    public string Path { get; set; } = "";
    public string Message { get; set; } = "";
}

public sealed class PrintJob
{
    [JsonPropertyName("_id")]
    public string Id { get; set; } = "";

    [JsonPropertyName("jobType")]
    public string JobType { get; set; } = "";

    [JsonPropertyName("payload")]
    [JsonConverter(typeof(GrillFlow.Core.Json.PrintJobPayloadConverter))]
    public PrintJobPayload Payload { get; set; } = new();

    [JsonPropertyName("status")]
    public string Status { get; set; } = "pending";

    [JsonIgnore]
    public bool IsKitchen =>
        string.Equals(JobType, "kitchen", StringComparison.OrdinalIgnoreCase);

    [JsonIgnore]
    public bool IsReceipt =>
        string.Equals(JobType, "receipt", StringComparison.OrdinalIgnoreCase);
}

public sealed class PrintJobPayload
{
    [JsonPropertyName("header")]
    public string? Header { get; set; }

    [JsonPropertyName("waiter")]
    public string? Waiter { get; set; }

    [JsonPropertyName("waiterName")]
    public string? WaiterName { get; set; }

    [JsonPropertyName("storeName")]
    public string? StoreName { get; set; }

    [JsonPropertyName("tableNumber")]
    public int TableNumber { get; set; }

    [JsonPropertyName("customerName")]
    public string? CustomerName { get; set; }

    [JsonPropertyName("openedAt")]
    public DateTime? OpenedAt { get; set; }

    [JsonPropertyName("guestCount")]
    public int GuestCount { get; set; } = 1;

    [JsonPropertyName("lines")]
    public List<PrintJobLine> Lines { get; set; } = [];

    [JsonPropertyName("subtotal")]
    public decimal Subtotal { get; set; }

    [JsonPropertyName("serviceFee")]
    public decimal ServiceFee { get; set; }

    [JsonPropertyName("discount")]
    public decimal Discount { get; set; }

    [JsonPropertyName("total")]
    public decimal Total { get; set; }

    [JsonPropertyName("paymentMethodName")]
    public string? PaymentMethodName { get; set; }

    [JsonIgnore]
    public string ResolvedWaiter =>
        !string.IsNullOrWhiteSpace(Waiter) ? Waiter! : (WaiterName ?? "");
}

public sealed class PrintJobLine
{
    [JsonPropertyName("name")]
    public string Name { get; set; } = "";

    /// <summary>Alias quando o job vem com campos do cardápio (nome/qtd/preco).</summary>
    [JsonPropertyName("nome")]
    public string? NomeAlias
    {
        get => null;
        set
        {
            if (!string.IsNullOrWhiteSpace(value) && string.IsNullOrWhiteSpace(Name))
                Name = value;
        }
    }

    [JsonPropertyName("qty")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleDecimalConverter))]
    public decimal Qty { get; set; }

    [JsonPropertyName("qtd")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleNullableDecimalConverter))]
    public decimal? QtdAlias
    {
        get => null;
        set
        {
            if (value is decimal d && Qty == 0) Qty = d;
        }
    }

    [JsonPropertyName("quantidade")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleNullableDecimalConverter))]
    public decimal? QuantidadeAlias
    {
        get => null;
        set
        {
            if (value is decimal d && Qty == 0) Qty = d;
        }
    }

    [JsonPropertyName("obs")]
    public string? Obs { get; set; }

    [JsonPropertyName("observacao")]
    public string? ObservacaoAlias
    {
        get => null;
        set
        {
            if (!string.IsNullOrWhiteSpace(value) && string.IsNullOrWhiteSpace(Obs))
                Obs = value;
        }
    }

    [JsonPropertyName("unitPrice")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleDecimalConverter))]
    public decimal UnitPrice { get; set; }

    [JsonPropertyName("preco")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleNullableDecimalConverter))]
    public decimal? PrecoAlias
    {
        get => null;
        set
        {
            if (value is decimal d && UnitPrice == 0) UnitPrice = d;
        }
    }

    [JsonPropertyName("lineTotal")]
    [JsonConverter(typeof(GrillFlow.Core.Json.FlexibleDecimalConverter))]
    public decimal LineTotal { get; set; }
}
