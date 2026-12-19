using GrillFlow.Core.Api;
using GrillFlow.Core.Models;

namespace GrillFlow.Core.Services;

public sealed class GrillApiService : IGrillSyncApi
{
    private readonly ConvexClient _client;

    public GrillApiService(ConvexClient client) => _client = client;

    private static async Task<List<T>> ListAsync<T>(Task<List<T>?> task)
    {
        var result = await task.ConfigureAwait(false);
        return result ?? [];
    }

    // —— Mesas / PDV ——
    public Task<List<GrillTable>> GetTablesAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<GrillTable>>("grill:getTables", new { }, ct));

    public Task<List<GrillOrder>> GetActiveOrdersAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<GrillOrder>>("grill:getActiveOrders", new { }, ct));

    public Task OpenTableAsync(int tableNumber, string? waiterName = null, CancellationToken ct = default) =>
        _client.MutationAsync("grill:openTable", new { tableNumber, waiterName }, ct);

    public Task SetTableWaiterAsync(int tableNumber, string? waiterName, CancellationToken ct = default) =>
        _client.MutationAsync("grill:setTableWaiter", new { tableNumber, waiterName }, ct);

    public Task CloseTableAsync(int tableNumber, object? payment = null, CancellationToken ct = default) =>
        _client.MutationAsync("grill:closeTable", payment == null
            ? new { tableNumber }
            : payment, ct);

    public Task CancelTableAsync(int tableNumber, CancellationToken ct = default) =>
        _client.MutationAsync("grill:cancelTable", new { tableNumber }, ct);

    public Task MergeTablesAsync(int sourceTable, int targetTable, CancellationToken ct = default) =>
        _client.MutationAsync("grill:mergeTables", new
        {
            sourceTableNumber = sourceTable,
            targetTableNumber = targetTable,
            sourceTable,
            targetTable,
        }, ct);

    public Task PlaceOrderAsync(int tableNumber, IEnumerable<object> items, CancellationToken ct = default) =>
        _client.MutationAsync("grill:placeOrder", new { tableNumber, items }, ct);

    public Task RemoveOrderItemAsync(
        int tableNumber,
        string itemName,
        decimal itemPrice,
        string? lineId = null,
        CancellationToken ct = default) =>
        _client.MutationAsync("grill:removeOrderItem", new { tableNumber, itemName, itemPrice, lineId }, ct);

    public Task RequestBillAsync(int tableNumber, CancellationToken ct = default) =>
        _client.MutationAsync("grill:requestBill", new { tableNumber }, ct);

    // —— Cardápio ——
    public Task<List<MenuItem>> GetMenuItemsAsync(
        string? categoria = null,
        bool includeInactive = false,
        CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<MenuItem>>("grill:getMenuItems",
            new
            {
                categoria = string.IsNullOrWhiteSpace(categoria) ? null : categoria,
                includeInactive,
            }, ct));

    public Task ToggleMenuItemStatusAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:toggleMenuItemStatus", new { id }, ct);

    public Task<List<MenuCategory>> GetMenuCategoriesAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<MenuCategory>>("grill:getMenuCategories", new { }, ct));

    public Task CreateMenuItemAsync(object item, CancellationToken ct = default) =>
        _client.MutationAsync("grill:createMenuItem", item, ct);

    public Task UpdateMenuItemAsync(object item, CancellationToken ct = default) =>
        _client.MutationAsync("grill:updateMenuItem", item, ct);

    public Task RemoveMenuItemAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:removeMenuItem", new { id }, ct);

    public Task CreateMenuCategoryAsync(string nome, CancellationToken ct = default) =>
        _client.QueryAsync<object>("grill:createMenuCategory", new { nome }, ct);

    public Task UpdateMenuCategoryAsync(string id, string nome, CancellationToken ct = default) =>
        _client.QueryAsync<object>("grill:updateMenuCategory", new { id, nome }, ct);

    public Task RemoveMenuCategoryAsync(string id, CancellationToken ct = default) =>
        _client.QueryAsync<object>("grill:removeMenuCategory", new { id }, ct);

    // —— Caixa ——
    public Task<CaixaSession?> GetCaixaAsync(CancellationToken ct = default) =>
        _client.QueryAsync<CaixaSession>("grill:getCaixa", new { }, ct);

    public Task AbrirCaixaAsync(decimal openingBalance, string? openedBy = null, string? notes = null, CancellationToken ct = default) =>
        _client.MutationAsync("grill:abrirCaixa", new
        {
            openedBy,
            initialBalance = openingBalance,
            openingBalance,
            notes,
        }, ct);

    /// <summary>Saldo final do último caixa fechado (null se não houver histórico).</summary>
    public async Task<decimal?> GetLastClosingBalanceAsync(CancellationToken ct = default)
    {
        var history = await GetCaixaHistoryAsync(ct);
        return history.Count == 0 ? null : history[0].CurrentBalance;
    }

    public Task FecharCaixaAsync(string caixaId, CancellationToken ct = default) =>
        _client.MutationAsync("grill:fecharCaixa", new { id = caixaId }, ct);

    public Task SangriaAsync(decimal amount, string? description = null, CancellationToken ct = default) =>
        _client.MutationAsync("grill:caixa:sangria", new { amount, description }, ct);

    public Task SuprimentoAsync(decimal amount, string? description = null, CancellationToken ct = default) =>
        _client.MutationAsync("grill:caixa:suprimento", new { amount, description }, ct);

    public Task<List<CaixaMovement>> GetCaixaMovementsAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<CaixaMovement>>("grill:caixa:movements", new { }, ct));

    public Task<List<CaixaSession>> GetCaixaHistoryAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<CaixaSession>>("grill:caixa:history", new { }, ct));

    public Task CounterSaleAsync(object sale, CancellationToken ct = default) =>
        _client.MutationAsync("grill:counterSale:create", sale, ct);

    // —— Comandas ——
    public Task<List<Comanda>> GetComandasAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<Comanda>>("grill:comandas:list", new { }, ct));

    public Task OpenComandaAsync(string? customerName = null, CancellationToken ct = default) =>
        _client.MutationAsync("grill:comandas:open", new { customerName }, ct);

    public Task AddComandaItemsAsync(string comandaId, IEnumerable<object> items, CancellationToken ct = default) =>
        _client.MutationAsync("grill:comandas:addItems", new { comandaId, items }, ct);

    public Task CloseComandaAsync(string comandaId, object? payment = null, CancellationToken ct = default) =>
        // payment já traz comandaId + campos flat (igual closeTable) — não aninhar em { payment }
        _client.MutationAsync("grill:comandas:close", payment == null
            ? new { comandaId }
            : payment, ct);

    public Task<List<GrillOrder>> GetComandaOrdersAsync(string comandaId, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<GrillOrder>>("grill:comandas:getOrders", new { comandaId }, ct));

    // —— Delivery ——
    /// <summary>
    /// Sem argumentos devolve só os pedidos ativos. scope: ativos | entregues | cancelados (os dois últimos são do dia).
    /// </summary>
    public Task<List<DeliveryOrder>> GetDeliveriesAsync(
        string? scope = null, string? type = null, string? search = null, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<DeliveryOrder>>(
            "grill:delivery:list", DeliveryPayloads.List(scope, type, search), ct));

    /// <summary>Últimos pedidos (não cancelados) de um cliente, por cadastro ou telefone.</summary>
    public Task<List<DeliveryOrder>> GetCustomerOrdersAsync(
        string? customerId, string? phone, int limit = 10, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<DeliveryOrder>>(
            "grill:delivery:byCustomer", DeliveryPayloads.CustomerHistory(customerId, phone, limit), ct));

    /// <param name="order">Monte com <see cref="DeliveryPayloads.Create"/>.</param>
    public Task CreateDeliveryAsync(object order, CancellationToken ct = default) =>
        _client.MutationAsync("grill:delivery:create", order, ct);

    /// <param name="payload">Monte com <see cref="DeliveryPayloads.UpdateStatus"/> (o servidor lê orderId, não id).</param>
    public Task UpdateDeliveryStatusAsync(object payload, CancellationToken ct = default) =>
        _client.MutationAsync("grill:delivery:updateStatus", payload, ct);

    public Task<List<Customer>> SearchCustomersAsync(string query, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<Customer>>("grill:customers:search", new { query }, ct));

    // —— Equipe ——
    public Task<List<Employee>> GetEmployeesAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<Employee>>("grill:getEmployees", new { }, ct));

    public Task CreateEmployeeAsync(object employee, CancellationToken ct = default) =>
        _client.MutationAsync("grill:createEmployee", employee, ct);

    public Task EditEmployeeAsync(object employee, CancellationToken ct = default) =>
        _client.MutationAsync("grill:editEmployee", employee, ct);

    public Task RemoveEmployeeAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:removeEmployee", new { id }, ct);

    public Task ToggleEmployeeStatusAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:toggleEmployeeStatus", new { id }, ct);

    public Task CreateEmployeeAccountAsync(object args, CancellationToken ct = default) =>
        _client.ActionAsync<object>("adminAuth:createEmployeeAccount", args, ct);

    public Task<UsernameCheckResult?> CheckUsernameAsync(string username, CancellationToken ct = default)
    {
        var encoded = Uri.EscapeDataString(username.Trim().ToLowerInvariant());
        return _client.GetJsonAsync<UsernameCheckResult>($"/auth/check-username?username={encoded}", ct);
    }

    public Task ChangeEmployeePasswordAsync(object args, CancellationToken ct = default) =>
        _client.ActionAsync<object>("adminAuth:changeEmployeePassword", args, ct);

    // —— Financeiro / Ops ——
    public Task<StrategicData?> GetStrategicDataAsync(CancellationToken ct = default) =>
        _client.QueryAsync<StrategicData>("grill:getStrategicData", new { }, ct);

    public Task<List<ProductRankRow>> GetTopProductsAsync(int days = 1, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<ProductRankRow>>("grill:reports:byProduct", new { days }, ct));

    public Task<List<EmployeeFeeRow>> GetEmployeeFeesAsync(int days = 1, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<EmployeeFeeRow>>("grill:reports:employeeFees", new { days }, ct));

    public Task<List<SalesMapCell>> GetSalesMapAsync(int days = 7, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<SalesMapCell>>("grill:reports:salesMap", new { days }, ct));

    public Task<FinanceData?> GetFinanceDataAsync(CancellationToken ct = default) =>
        _client.QueryAsync<FinanceData>("grill:getFinanceData", new { }, ct);

    public Task AddTransactionAsync(object tx, CancellationToken ct = default) =>
        _client.MutationAsync("grill:addTransaction", tx, ct);

    public Task<List<AccountReceivable>> GetAccountsReceivableAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<AccountReceivable>>("grill:accountsReceivable:list", new { }, ct));

    public Task PayReceivableAsync(string id, decimal amount, CancellationToken ct = default) =>
        _client.MutationAsync("grill:accountsReceivable:pay", new { id, amount }, ct);

    public Task StockAdjustAsync(string menuItemId, decimal quantity, string? reason = null, CancellationToken ct = default) =>
        _client.MutationAsync("grill:stock:adjust", new { menuItemId, quantity, reason }, ct);

    public Task CancelSaleAsync(string saleId, string? reason = null, bool refundCaixa = true, CancellationToken ct = default) =>
        _client.MutationAsync("grill:cancelSale", new { saleId, reason, refundCaixa }, ct);

    public Task<PdvConfig?> GetConfigAsync(CancellationToken ct = default) =>
        _client.QueryAsync<PdvConfig>("grill:config:get", new { }, ct);

    public Task UpdateConfigAsync(object config, CancellationToken ct = default) =>
        _client.MutationAsync("grill:config:update", config, ct);

    public Task RenumberTableAsync(int from, int to, CancellationToken ct = default) =>
        _client.MutationAsync("grill:tables:renumber", new { from, to }, ct);

    public Task<List<Customer>> GetCustomersAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<Customer>>("grill:customers:list", new { }, ct));

    /// <summary>Cria o cliente e devolve o id gerado pelo servidor.</summary>
    public async Task<string?> CreateCustomerAsync(object customer, CancellationToken ct = default) =>
        await _client.MutationAsync<string>("grill:customers:create", customer, ct);

    public Task UpdateCustomerAsync(object customer, CancellationToken ct = default) =>
        _client.MutationAsync("grill:customers:update", customer, ct);

    public Task RemoveCustomerAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:customers:remove", new { id }, ct);

    public Task CreatePaymentMethodAsync(string name, CancellationToken ct = default) =>
        _client.MutationAsync("grill:paymentMethods:create", new { name }, ct);

    public Task RemovePaymentMethodAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:paymentMethods:remove", new { id }, ct);

    public Task CreateSectorAsync(string name, CancellationToken ct = default) =>
        _client.MutationAsync("grill:sectors:create", new { name }, ct);

    public Task RemoveSectorAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:sectors:remove", new { id }, ct);

    public Task<object?> GetReportAsync(string reportKey, object? args = null, CancellationToken ct = default) =>
        _client.QueryAsync<object>($"grill:reports:{reportKey}", args ?? new { }, ct);

    // —— Billing ——
    public Task<SubscriptionInfo?> GetSubscriptionAsync(CancellationToken ct = default) =>
        _client.QueryAsync<SubscriptionInfo>("grill_billing:getSubscription", new { }, ct);

    public Task<List<InvoiceDto>> GetInvoicesAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<InvoiceDto>>("grill_billing:getInvoices", new { }, ct));

    public Task<object?> CreatePaymentAsync(object args, CancellationToken ct = default) =>
        _client.MutationAsync<object>("grill_billing:createPayment", args, ct);

    public Task ActivatePlanAsync(string plan, CancellationToken ct = default) =>
        _client.MutationAsync("grill_billing:activatePlan", new { plan }, ct);

    // —— Sync ——
    public Task<object?> SyncPullAsync(object args, CancellationToken ct = default) =>
        _client.QueryAsync<object>("grill:sync:pull", args, ct);

    public Task<object?> SyncPushAsync(object args, CancellationToken ct = default) =>
        _client.MutationAsync<object>("grill:sync:push", args, ct);

    public Task<List<PrintJob>> ClaimPrintJobsAsync(int limit = 5, CancellationToken ct = default) =>
        ListAsync(_client.MutationAsync<List<PrintJob>>("grill:printJobs:claim", new { limit }, ct));

    public Task AckPrintJobAsync(string id, bool printed, string? error = null, CancellationToken ct = default) =>
        _client.MutationAsync("grill:printJobs:ack", new
        {
            id,
            status = printed ? "printed" : "failed",
            error,
        }, ct);
}
