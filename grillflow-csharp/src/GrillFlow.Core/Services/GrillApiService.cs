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

    // —— Histórico de mesas (somente leitura) ——
    public Task<List<MesaSaleSummary>> GetMesaSalesAsync(DateTime businessDate, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<MesaSaleSummary>>("grill:sales:list",
            new { businessDate = businessDate.ToString("yyyy-MM-dd"), modality = "mesa", status = "closed" }, ct));

    public async Task<SaleDetail> GetSaleAsync(string saleId, CancellationToken ct = default) =>
        await _client.QueryAsync<SaleDetail>("grill:sales:get", new { saleId }, ct).ConfigureAwait(false) ?? new SaleDetail();

    public Task<List<CancelledTableOrder>> GetCancelledTableOrdersAsync(DateTime businessDate, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<CancelledTableOrder>>("grill:orders:listCancelled",
            new { businessDate = businessDate.ToString("yyyy-MM-dd"), limit = 500 }, ct));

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

    public Task CancelTableAsync(int tableNumber, string? reason = null, CancellationToken ct = default) =>
        _client.MutationAsync("grill:cancelTable", new { tableNumber, reason }, ct);

    /// <summary>Cancela a mesa descartando os pagamentos parciais (o servidor recusa sem essa confirmação).</summary>
    public Task CancelTableDiscardingPaymentsAsync(int tableNumber, string? reason = null, CancellationToken ct = default) =>
        _client.MutationAsync("grill:cancelTable", new { tableNumber, discardPayments = true, reason }, ct);

    // —— Pagamento parcial / dividido da mesa (sempre online: dinheiro já recebido) ——
    public Task<List<TablePaymentRecord>> GetTablePaymentsAsync(int tableNumber, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<TablePaymentRecord>>("grill:listTablePayments", new { tableNumber }, ct));

    public Task AddTablePaymentAsync(
        int tableNumber,
        PaymentMethod method,
        decimal amount,
        IEnumerable<ChargeEntry> allocations,
        decimal serviceFee,
        decimal discount,
        string? discountReason = null,
        string? customerId = null,
        decimal surcharge = 0m,
        decimal? serviceOverride = null,
        CancellationToken ct = default) =>
        _client.MutationAsync("grill:addTablePayment", new
        {
            tableNumber,
            paymentMethodId = string.IsNullOrWhiteSpace(method.Id) ? null : method.Id,
            paymentMethodName = method.Name,
            paymentType = method.Type,
            isOnCredit = method.IsOnCredit,
            amount,
            allocations = allocations.Select(a => new { lineId = a.LineId, name = a.Name, amount = a.Amount }).ToList(),
            serviceFee,
            discount,
            discountReason,
            customerId,
            surcharge,
            serviceOverride,
        }, ct);

    public Task RemoveTablePaymentAsync(int tableNumber, string paymentId, CancellationToken ct = default) =>
        _client.MutationAsync("grill:removeTablePayment", new { tableNumber, paymentId }, ct);

    /// <param name="moveIfFree">Destino livre: muda a mesa e libera a origem, em vez de agrupar.</param>
    public Task MergeTablesAsync(int sourceTable, int targetTable, bool moveIfFree = false, CancellationToken ct = default) =>
        _client.MutationAsync("grill:mergeTables", new
        {
            sourceTableNumber = sourceTable,
            targetTableNumber = targetTable,
            moveIfFree,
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

    public Task SetOrderItemNoteAsync(int tableNumber, string lineId, string? note, CancellationToken ct = default) =>
        _client.MutationAsync("grill:setOrderItemNote", new { tableNumber, lineId, note }, ct);

    public Task SetTableInfoAsync(int tableNumber, string? ident, int guestCount, CancellationToken ct = default) =>
        _client.MutationAsync("grill:setTableInfo", new { tableNumber, ident, guestCount }, ct);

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

    /// <summary>Cadastro de produtos: inclui inativos e marca os já vendidos.</summary>
    public Task<List<MenuItem>> GetMenuItemsAdminAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<MenuItem>>("grill:getMenuItems",
            new { includeInactive = true, includeSales = true }, ct));

    /// <summary>Envia a foto e devolve a URL pública para gravar no produto.</summary>
    public async Task<string> UploadImageAsync(byte[] bytes, string contentType, CancellationToken ct = default)
    {
        var uploadUrl = await _client.MutationAsync<string>("auth:generateUploadUrl", new { }, ct).ConfigureAwait(false);
        if (string.IsNullOrWhiteSpace(uploadUrl))
            throw new InvalidOperationException("O servidor não liberou o envio da foto.");
        return await _client.UploadFileAsync(uploadUrl, bytes, contentType, ct).ConfigureAwait(false);
    }

    public Task ToggleMenuItemStatusAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:toggleMenuItemStatus", new { id }, ct);

    public Task<List<MenuCategory>> GetMenuCategoriesAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<MenuCategory>>("grill:getMenuCategories", new { }, ct));

    public async Task<string> CreateMenuItemAsync(object item, CancellationToken ct = default) =>
        await _client.MutationAsync<string>("grill:createMenuItem", item, ct).ConfigureAwait(false) ?? "";

    public Task UpdateMenuItemAsync(object item, CancellationToken ct = default) =>
        _client.MutationAsync("grill:updateMenuItem", item, ct);

    /// <summary>Altera o preço de vários itens de uma vez (transação única no servidor; só admin).</summary>
    public Task BulkUpdateMenuPricesAsync(IEnumerable<(string Id, decimal Preco)> prices, CancellationToken ct = default) =>
        _client.MutationAsync("grill:menuItems:bulkPrice",
            new { prices = prices.Select(p => new { id = p.Id, preco = p.Preco }).ToList() }, ct);

    /// <summary>
    /// Versão com variações: além do preço-base dos produtos, altera o preço de opções de grupos globais
    /// (vale para todos os produtos vinculados ao grupo).
    /// </summary>
    public Task BulkUpdateMenuPricesAsync(
        IEnumerable<(string Id, decimal Preco)> items,
        IEnumerable<(string GroupId, string OptionNome, decimal Preco)> options,
        CancellationToken ct = default)
    {
        var prices = new List<object>();
        prices.AddRange(items.Select(p => (object)new { id = p.Id, preco = p.Preco }));
        prices.AddRange(options.Select(o => (object)new { groupId = o.GroupId, optionNome = o.OptionNome, preco = o.Preco }));
        return _client.MutationAsync("grill:menuItems:bulkPrice", new { prices }, ct);
    }

    public Task RemoveMenuItemAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:removeMenuItem", new { id }, ct);

    /// <summary>Grupos de opções globais (adicionais e variações) com os produtos vinculados.</summary>
    public Task<List<OptionGroupDef>> GetOptionGroupsAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<OptionGroupDef>>("grill:getOptionGroups", new { }, ct));

    /// <summary>Cria (Id vazio) ou atualiza o grupo; o servidor atualiza as opções dos produtos vinculados.</summary>
    public async Task<string> SaveOptionGroupAsync(OptionGroupDef group, CancellationToken ct = default) =>
        await _client.MutationAsync<string>("grill:saveOptionGroup", new
        {
            id = string.IsNullOrWhiteSpace(group.Id) ? null : group.Id,
            nome = group.Nome,
            tipo = group.Tipo,
            obrigatorio = group.Obrigatorio,
            min = group.Min,
            max = group.Max,
            ativo = group.Ativo,
            opcoes = group.Opcoes,
            produtoIds = group.ProdutoIds,
        }, ct).ConfigureAwait(false) ?? "";

    public Task RemoveOptionGroupAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:removeOptionGroup", new { id }, ct);

    /// <summary>Cadastro: todas as categorias (ativas e inativas) na ordem definida pelo usuário.</summary>
    public Task<List<MenuCategory>> GetMenuCategoriesAdminAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<MenuCategory>>("grill:getMenuCategoriesAdmin", new { }, ct));

    public Task SetMenuCategoryActiveAsync(string id, bool ativo, CancellationToken ct = default) =>
        _client.QueryAsync<object>("grill:setMenuCategoryActive", new { id, ativo }, ct);

    public Task ReorderMenuCategoriesAsync(IReadOnlyList<string> ids, CancellationToken ct = default) =>
        _client.QueryAsync<object>("grill:reorderMenuCategories", new { ids }, ct);

    public Task CreateMenuCategoryAsync(string nome, CancellationToken ct = default) =>
        _client.QueryAsync<object>("grill:createMenuCategory", new { nome }, ct);

    public Task UpdateMenuCategoryAsync(string id, string nome, CancellationToken ct = default) =>
        _client.QueryAsync<object>("grill:updateMenuCategory", new { id, nome }, ct);

    public Task RemoveMenuCategoryAsync(string id, CancellationToken ct = default) =>
        _client.QueryAsync<object>("grill:removeMenuCategory", new { id }, ct);

    // —— Caixa ——
    public Task<CaixaSession?> GetCaixaAsync(CancellationToken ct = default) =>
        _client.QueryAsync<CaixaSession>("grill:getCaixa", new { }, ct);

    /// <param name="id">Id gerado no PDV: o mesmo caixa é reconhecido no fechamento feito offline.</param>
    public Task AbrirCaixaAsync(decimal openingBalance, string id, long openedAt, string? notes = null, CancellationToken ct = default) =>
        _client.MutationAsync("grill:abrirCaixa", new
        {
            id,
            openedAt,
            initialBalance = openingBalance,
            openingBalance,
            notes,
        }, ct);

    /// <summary>Saldo final do último caixa fechado (null se não houver histórico).</summary>
    public async Task<decimal?> GetLastClosingBalanceAsync(CancellationToken ct = default)
    {
        var history = await GetCaixaHistoryAsync(ct);
        return history.Count == 0 ? null : history[0].DrawerBalance;
    }

    public Task FecharCaixaAsync(string caixaId, CancellationToken ct = default) =>
        _client.MutationAsync("grill:fecharCaixa", new { id = caixaId }, ct);

    public Task FecharCaixaAsync(string caixaId, IReadOnlyList<CaixaCountedPayment>? counted, string? notes, CancellationToken ct = default) =>
        _client.MutationAsync("grill:fecharCaixa", new { id = caixaId, counted, notes }, ct);

    /// <summary>Frentes de caixa abertas da loja (inclui a do operador, com IsMine).</summary>
    public Task<List<CaixaSession>> GetOpenCaixasAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<CaixaSession>>("grill:caixa:listOpen", new { }, ct));

    public Task TransferCaixaAsync(string toCaixaId, decimal amount, string? description = null, CancellationToken ct = default) =>
        _client.MutationAsync("grill:caixa:transfer", new { toCaixaId, amount, description }, ct);

    /// <summary>Esperado por forma de pagamento do caixa aberto (conferência do fechamento).</summary>
    public Task<CaixaClosingPreview?> GetCaixaClosingPreviewAsync(CancellationToken ct = default) =>
        _client.QueryAsync<CaixaClosingPreview>("grill:caixa:closingPreview", new { }, ct);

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

    public Task OpenComandaAsync(string? customerName = null, int? tableNumber = null, string? localComandaId = null,
        CancellationToken ct = default) =>
        _client.MutationAsync("grill:comandas:open", new { customerName, tableNumber, localComandaId }, ct);

    public Task RemoveComandaOrderItemAsync(string comandaId, string? lineId, string itemName, CancellationToken ct = default) =>
        _client.MutationAsync("grill:comandas:removeOrderItem", new { comandaId, lineId, itemName }, ct);

    public Task SetComandaOrderItemNoteAsync(string comandaId, string lineId, string? note, CancellationToken ct = default) =>
        _client.MutationAsync("grill:comandas:setOrderItemNote", new { comandaId, lineId, note }, ct);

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

    // —— Cupons de desconto ——
    public Task<List<Coupon>> GetCouponsAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<Coupon>>("grill:coupons:list", new { }, ct));

    /// <summary>Confere o código no servidor; erro com a mensagem pronta se não vale. Devolve o cupom.</summary>
    public async Task<Coupon> ValidateCouponAsync(string code, decimal subtotal, CancellationToken ct = default) =>
        await _client.QueryAsync<Coupon>("grill:coupons:validate", new { code, subtotal }, ct)
        ?? throw new InvalidOperationException("Cupom inválido.");

    public Task CreateCouponAsync(object coupon, CancellationToken ct = default) =>
        _client.MutationAsync("grill:coupons:create", coupon, ct);

    public Task UpdateCouponAsync(object coupon, CancellationToken ct = default) =>
        _client.MutationAsync("grill:coupons:update", coupon, ct);

    public Task RemoveCouponAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:coupons:remove", new { id }, ct);

    // —— Acerto de entregadores (somente administrador) ——
    public Task<List<DriverSettlementRow>> GetDriverSettlementAsync(
        string from, string to, string? driver = null, string? status = null, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<DriverSettlementRow>>(
            "grill:driverSettlement:summary", new { from, to, driver, status }, ct));

    public async Task<DriverDetails> GetDriverDetailsAsync(string driver, string from, string to, CancellationToken ct = default) =>
        await _client.QueryAsync<DriverDetails>("grill:driverSettlement:details", new { driver, from, to }, ct)
        ?? new DriverDetails { Driver = driver };

    public Task SetDriverCommissionAsync(string orderId, decimal commission, CancellationToken ct = default) =>
        _client.MutationAsync("grill:driverSettlement:setCommission", new { orderId, commission }, ct);

    public Task SetDriverDailyAsync(string driver, string day, decimal amount, CancellationToken ct = default) =>
        _client.MutationAsync("grill:driverSettlement:setDaily", new { driver, day, amount }, ct);

    public async Task<DriverSettleResult> SettleDriverAsync(string driver, string from, string to, CancellationToken ct = default) =>
        await _client.MutationAsync<DriverSettleResult>("grill:driverSettlement:settle", new { driver, from, to }, ct)
        ?? new DriverSettleResult();

    public Task UpdateDriverPayAsync(string id, decimal dailyRate, decimal defaultCommission, CancellationToken ct = default) =>
        _client.MutationAsync("grill:drivers:update", new { id, dailyRate, defaultCommission }, ct);

    // —— Acerto de garçons (somente administrador) ——
    public Task<List<WaiterSettlementRow>> GetWaiterSettlementAsync(
        string from, string to, string? waiter = null, string? status = null, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<WaiterSettlementRow>>(
            "grill:waiterSettlement:summary", new { from, to, waiter, status }, ct));

    public async Task<WaiterDetails> GetWaiterDetailsAsync(string waiter, string from, string to, CancellationToken ct = default) =>
        await _client.QueryAsync<WaiterDetails>("grill:waiterSettlement:details", new { waiter, from, to }, ct)
        ?? new WaiterDetails { Waiter = waiter };

    public async Task<WaiterSettleResult> SettleWaiterAsync(string waiter, string from, string to, CancellationToken ct = default) =>
        await _client.MutationAsync<WaiterSettleResult>("grill:waiterSettlement:settle", new { waiter, from, to }, ct)
        ?? new WaiterSettleResult();

    // —— Categorias financeiras ——
    public Task<List<FinanceCategory>> GetFinanceCategoriesAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<FinanceCategory>>("grill:financeCategories:list", new { }, ct));

    /// <param name="dreGroup">Grupo no DRE; vazio = padrão.</param>
    /// <param name="color"><c>#RRGGBB</c> ou vazio.</param>
    /// <param name="parentId">Quando informado, cria subcategoria (herda tipo e DRE do pai).</param>
    public Task CreateFinanceCategoryAsync(string name, string type, string dreGroup = "", string color = "", string parentId = "", CancellationToken ct = default) =>
        _client.MutationAsync("grill:financeCategories:create", new { name, type, dreGroup, color, parentId }, ct);

    public Task UpdateFinanceCategoryAsync(string id, string name, string type, string dreGroup = "", string color = "", CancellationToken ct = default) =>
        _client.MutationAsync("grill:financeCategories:update", new { id, name, type, dreGroup, color }, ct);

    /// <summary>Grava a ordem das categorias (ou subcategorias) irmãs: <paramref name="ids"/>[0] é a primeira.</summary>
    public Task ReorderFinanceCategoriesAsync(IEnumerable<string> ids, CancellationToken ct = default) =>
        _client.MutationAsync("grill:financeCategories:reorder", new { ids = ids.ToArray() }, ct);

    public Task RemoveFinanceCategoryAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:financeCategories:remove", new { id }, ct);

    // —— Fornecedores (somente administrador) ——
    public Task<List<Supplier>> GetSuppliersAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<Supplier>>("grill:suppliers:list", new { }, ct));

    public Task CreateSupplierAsync(object supplier, CancellationToken ct = default) =>
        _client.MutationAsync("grill:suppliers:create", supplier, ct);

    public Task UpdateSupplierAsync(object supplier, CancellationToken ct = default) =>
        _client.MutationAsync("grill:suppliers:update", supplier, ct);

    public Task RemoveSupplierAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:suppliers:remove", new { id }, ct);

    // —— Contas financeiras: Cofre, Banco… (somente administrador) ——
    public Task<List<BankAccount>> GetBankAccountsAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<BankAccount>>("grill:bankAccounts:list", new { }, ct));

    public Task CreateBankAccountAsync(string name, string icon, CancellationToken ct = default) =>
        _client.MutationAsync("grill:bankAccounts:create", new { name, icon }, ct);

    public Task UpdateBankAccountAsync(string id, string name, string icon, CancellationToken ct = default) =>
        _client.MutationAsync("grill:bankAccounts:update", new { id, name, icon }, ct);

    public Task RemoveBankAccountAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:bankAccounts:remove", new { id }, ct);

    // —— Contas a pagar (somente administrador) ——
    /// <summary>status: todos | aberto (inclui vencidas) | vencido | pago.</summary>
    public Task<List<AccountPayable>> GetPayablesAsync(string? status = null, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<AccountPayable>>("grill:payables:list", new { status }, ct));

    public Task CreatePayableAsync(object payable, CancellationToken ct = default) =>
        _client.MutationAsync("grill:payables:create", payable, ct);

    public Task UpdatePayableAsync(object payable, CancellationToken ct = default) =>
        _client.MutationAsync("grill:payables:update", payable, ct);

    public Task RemovePayableAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:payables:remove", new { id }, ct);

    /// <summary>fromCaixa=true tira o valor do caixa aberto; false só registra o pagamento (Pix/banco).</summary>
    public Task PayPayableAsync(string id, decimal amount, bool fromCaixa, CancellationToken ct = default) =>
        _client.MutationAsync("grill:payables:pay", new { id, amount, fromCaixa }, ct);

    // —— Lançamentos financeiros (somente administrador) ——
    /// <summary>
    /// type: income | expense | null (todos); category: nome exato ou null; status: paid | unpaid | null;
    /// dateBasis: due | issue | paid (qual data o período filtra).
    /// </summary>
    public async Task<LedgerResult> GetLedgerAsync(
        string from, string to, string? type = null, string? category = null,
        string? status = null, string dateBasis = "due", CancellationToken ct = default) =>
        await _client.QueryAsync<LedgerResult>("grill:ledger:list", new { from, to, type, category, status, dateBasis }, ct) ?? new LedgerResult();

    public Task CreateLedgerEntryAsync(object entry, CancellationToken ct = default) =>
        _client.MutationAsync("grill:ledger:create", entry, ct);

    public Task UpdateLedgerEntryAsync(object entry, CancellationToken ct = default) =>
        _client.MutationAsync("grill:ledger:update", entry, ct);

    /// <summary>Transferência entre contas: despesa na origem + receita no destino, ambas pagas.</summary>
    public Task CreateLedgerTransferAsync(string fromAccountId, string toAccountId, decimal amount, string date, string description,
        CancellationToken ct = default) =>
        _client.MutationAsync("grill:ledger:transfer", new { fromAccountId, toAccountId, amount, date, description }, ct);

    /// <summary>Marca como pago (na conta informada) ou desfaz o pagamento.</summary>
    public Task SetLedgerPaidAsync(string id, bool paid, string? bankAccountId, string? paidDate, string? paymentMethod,
        CancellationToken ct = default) =>
        _client.MutationAsync("grill:ledger:setPaid", new { id, paid, bankAccountId, paidDate, paymentMethod }, ct);

    public Task RemoveLedgerEntryAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:ledger:remove", new { id }, ct);

    // —— Ingredientes e insumos (somente administrador) ——
    public Task<List<IngredientGroup>> GetIngredientGroupsAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<IngredientGroup>>("grill:ingredientGroups:list", new { }, ct));

    public Task CreateIngredientGroupAsync(string name, string? parentId = null, bool composesCmv = true, CancellationToken ct = default) =>
        _client.MutationAsync("grill:ingredientGroups:create", new { name, parentId, composesCmv }, ct);

    public Task UpdateIngredientGroupAsync(string id, string name, string? parentId = null, bool composesCmv = true, CancellationToken ct = default) =>
        _client.MutationAsync("grill:ingredientGroups:update", new { id, name, parentId, composesCmv }, ct);

    public Task RemoveIngredientGroupAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:ingredientGroups:remove", new { id }, ct);

    public Task<List<Ingredient>> GetIngredientsAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<Ingredient>>("grill:ingredients:list", new { }, ct));

    public Task CreateIngredientAsync(object ingredient, CancellationToken ct = default) =>
        _client.MutationAsync("grill:ingredients:create", ingredient, ct);

    public Task UpdateIngredientAsync(object ingredient, CancellationToken ct = default) =>
        _client.MutationAsync("grill:ingredients:update", ingredient, ct);

    public Task RemoveIngredientAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:ingredients:remove", new { id }, ct);

    /// <summary>mode: entrada | saida | ajuste (quantity = novo saldo).</summary>
    public Task AdjustIngredientAsync(string id, string mode, decimal quantity, string? notes, CancellationToken ct = default) =>
        _client.MutationAsync("grill:ingredients:adjust", new { id, mode, quantity, notes }, ct);

    /// <summary>kind: todos | ingrediente | produto; type: entrada | saida | ajuste | null.</summary>
    public async Task<StockMovementsResult> GetStockMovementsAsync(
        string from, string to, string kind = "todos", string? type = null, string? search = null, CancellationToken ct = default) =>
        await _client.QueryAsync<StockMovementsResult>("grill:stock:movements", new { from, to, kind, type, search }, ct) ?? new StockMovementsResult();

    // —— Ficha técnica (somente administrador) ——
    public Task<List<RecipeProduct>> GetRecipeProductsAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<RecipeProduct>>("grill:recipes:list", new { }, ct));

    public async Task<RecipeDetail> GetRecipeAsync(string menuItemId, CancellationToken ct = default) =>
        await _client.QueryAsync<RecipeDetail>("grill:recipes:get", new { menuItemId }, ct) ?? new RecipeDetail();

    /// <summary>Substitui a ficha do produto; lista vazia limpa a ficha.</summary>
    public Task SaveRecipeAsync(string menuItemId, IEnumerable<object> items, CancellationToken ct = default) =>
        _client.MutationAsync("grill:recipes:save", new { menuItemId, items }, ct);

    // —— Notas de entrada (somente administrador) ——
    public Task<List<StockEntry>> GetStockEntriesAsync(string from, string to, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<StockEntry>>("grill:stockEntries:list", new { from, to }, ct));

    public Task<List<StockEntryItem>> GetStockEntryItemsAsync(string id, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<StockEntryItem>>("grill:stockEntries:get", new { id }, ct));

    public Task CreateStockEntryAsync(object entry, CancellationToken ct = default) =>
        _client.MutationAsync("grill:stockEntries:create", entry, ct);

    public Task CancelStockEntryAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:stockEntries:cancel", new { id }, ct);

    // —— Ordens de compra (somente administrador) ——
    public Task<List<PurchaseOrder>> GetPurchaseOrdersAsync(string from, string to, string? status = null, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<PurchaseOrder>>("grill:purchaseOrders:list", new { from, to, status }, ct));

    public async Task<PurchaseOrderDetail> GetPurchaseOrderAsync(string id, CancellationToken ct = default) =>
        await _client.QueryAsync<PurchaseOrderDetail>("grill:purchaseOrders:get", new { id }, ct) ?? new PurchaseOrderDetail();

    /// <summary>Sem id cria um rascunho; com id substitui uma ordem ainda em rascunho.</summary>
    public Task SavePurchaseOrderAsync(object order, CancellationToken ct = default) =>
        _client.MutationAsync("grill:purchaseOrders:save", order, ct);

    public Task SendPurchaseOrderAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:purchaseOrders:send", new { id }, ct);

    public Task ReceivePurchaseOrderAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:purchaseOrders:receive", new { id }, ct);

    public Task CancelPurchaseOrderAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:purchaseOrders:cancel", new { id }, ct);

    // —— Dados da loja ——
    public async Task<StoreProfile> GetStoreProfileAsync(CancellationToken ct = default) =>
        await _client.QueryAsync<StoreProfile>("grill:storeProfile:get", new { }, ct) ?? new StoreProfile();

    public Task SaveStoreProfileAsync(StoreProfile profile, CancellationToken ct = default) =>
        _client.MutationAsync("grill:storeProfile:update", profile, ct);

    // —— Dados fiscais (somente administrador) ——
    public async Task<FiscalProfile> GetFiscalProfileAsync(CancellationToken ct = default) =>
        await _client.QueryAsync<FiscalProfile>("grill:fiscalProfile:get", new { }, ct) ?? new FiscalProfile();

    public Task SaveFiscalProfileAsync(FiscalProfile profile, CancellationToken ct = default) =>
        _client.MutationAsync("grill:fiscalProfile:update", profile, ct);

    // —— Áreas de entrega ——
    public Task<List<DeliveryArea>> GetDeliveryAreasAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<DeliveryArea>>("grill:deliveryAreas:list", new { }, ct));

    public Task CreateDeliveryAreaAsync(string name, decimal fee, decimal minOrder, int? etaMinutes, CancellationToken ct = default) =>
        _client.MutationAsync("grill:deliveryAreas:create", new { name, fee, minOrder, etaMinutes }, ct);

    public Task UpdateDeliveryAreaAsync(string id, string name, decimal fee, decimal minOrder, int? etaMinutes, CancellationToken ct = default) =>
        _client.MutationAsync("grill:deliveryAreas:update", new { id, name, fee, minOrder, etaMinutes }, ct);

    public Task RemoveDeliveryAreaAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:deliveryAreas:remove", new { id }, ct);

    /// <summary>Canais de venda do restaurante (o servidor cria os padrões na primeira consulta).</summary>
    public Task<List<SalesChannel>> GetSalesChannelsAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<SalesChannel>>("grill:salesChannels:list", new { }, ct));

    public Task CreateSalesChannelAsync(string name, CancellationToken ct = default) =>
        _client.MutationAsync("grill:salesChannels:create", DeliveryPayloads.SalesChannel(name), ct);

    public Task RenameSalesChannelAsync(string id, string name, CancellationToken ct = default) =>
        _client.MutationAsync("grill:salesChannels:update", DeliveryPayloads.SalesChannel(id, name), ct);

    public Task RemoveSalesChannelAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:salesChannels:remove", DeliveryPayloads.SalesChannelId(id), ct);

    public Task<List<Driver>> GetDriversAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<Driver>>("grill:drivers:list", new { }, ct));

    public Task CreateDriverAsync(string name, CancellationToken ct = default) =>
        _client.MutationAsync("grill:drivers:create", DeliveryPayloads.SalesChannel(name), ct);

    public Task RemoveDriverAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:drivers:remove", DeliveryPayloads.SalesChannelId(id), ct);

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

    // —— Cadastros da loja: motivos de cancelamento, status da venda, turnos ——
    public Task<List<CancelReason>> GetCancelReasonsAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<CancelReason>>("grill:cancelReasons:list", new { }, ct));

    public Task CreateCancelReasonAsync(string name, CancellationToken ct = default) =>
        _client.MutationAsync("grill:cancelReasons:create", new { name = name.Trim() }, ct);

    public Task UpdateCancelReasonAsync(string id, string name, CancellationToken ct = default) =>
        _client.MutationAsync("grill:cancelReasons:update", new { id, name = name.Trim() }, ct);

    public Task RemoveCancelReasonAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:cancelReasons:remove", new { id }, ct);

    public Task<List<SaleStatus>> GetSaleStatusesAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<SaleStatus>>("grill:saleStatuses:list", new { }, ct));

    public Task CreateSaleStatusAsync(string name, string color, CancellationToken ct = default) =>
        _client.MutationAsync("grill:saleStatuses:create", new { name = name.Trim(), color }, ct);

    public Task UpdateSaleStatusAsync(string id, string name, string color, CancellationToken ct = default) =>
        _client.MutationAsync("grill:saleStatuses:update", new { id, name = name.Trim(), color }, ct);

    public Task RemoveSaleStatusAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:saleStatuses:remove", new { id }, ct);

    public Task<List<Shift>> GetShiftsAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<Shift>>("grill:shifts:list", new { }, ct));

    public Task CreateShiftAsync(string name, string startTime, string endTime, CancellationToken ct = default) =>
        _client.MutationAsync("grill:shifts:create", new { name = name.Trim(), startTime, endTime }, ct);

    public Task UpdateShiftAsync(string id, string name, string startTime, string endTime, CancellationToken ct = default) =>
        _client.MutationAsync("grill:shifts:update", new { id, name = name.Trim(), startTime, endTime }, ct);

    public Task RemoveShiftAsync(string id, CancellationToken ct = default) =>
        _client.MutationAsync("grill:shifts:remove", new { id }, ct);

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

    /// <summary>Admin redefine a senha de um colaborador (ele troca no próximo login).</summary>
    public Task ResetEmployeePasswordAsync(string employeeId, string newPassword, CancellationToken ct = default) =>
        _client.ActionAsync<object>("adminAuth:resetEmployeePassword", new { employeeId, newPassword }, ct);

    /// <summary>Grava os módulos liberados; <c>null</c> volta ao padrão do cargo.</summary>
    public Task SetEmployeePermissionsAsync(string employeeId, IReadOnlyCollection<string>? permissions, CancellationToken ct = default) =>
        _client.MutationAsync("grill:setEmployeePermissions", new { employeeId, permissions }, ct);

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

    public Task PayReceivableAsync(string id, decimal amount, PaymentMethod method, CancellationToken ct = default) =>
        _client.MutationAsync("grill:accountsReceivable:pay",
            new { id, amount, paymentMethodId = method.Id, paymentMethodName = method.Name, paymentType = method.Type }, ct);

    public Task StockAdjustAsync(string menuItemId, decimal quantity, string? reason = null, CancellationToken ct = default) =>
        _client.MutationAsync("grill:stock:adjust", new { menuItemId, quantity, reason }, ct);

    public Task CancelSaleAsync(string saleId, string? reason = null, bool refundCaixa = true, CancellationToken ct = default) =>
        _client.MutationAsync("grill:cancelSale", new { saleId, reason, refundCaixa }, ct);

    public Task<PdvConfig?> GetConfigAsync(CancellationToken ct = default) =>
        _client.QueryAsync<PdvConfig>("grill:config:get", new { }, ct);

    public Task UpdateConfigAsync(object config, CancellationToken ct = default) =>
        _client.MutationAsync("grill:config:update", config, ct);

    /// <summary>
    /// Mesa ocupada (status diferente de livre) ou com pedido ativo: não pode ser renumerada nem removida.
    /// Consulta direto a API, sem cache offline.
    /// </summary>
    public async Task<bool> IsTableBusyAsync(int tableNumber, CancellationToken ct = default)
    {
        var tables = await GetTablesAsync(ct);
        if (tables.Any(t => t.TableNumber == tableNumber && t.StatusKey != "livre")) return true;
        var orders = await GetActiveOrdersAsync(ct);
        return orders.Any(o => o.TableNumber == tableNumber);
    }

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

    // —— Formas de pagamento, métodos (relatório) e frentes de caixa (somente administrador) ——
    /// <summary>Cadastro completo, incluindo as desativadas.</summary>
    public Task<List<PaymentMethod>> GetAllPaymentMethodsAsync(CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<PaymentMethod>>("grill:paymentMethods:list", new { }, ct));

    public Task CreatePaymentMethodAsync(string name, string type, CancellationToken ct = default) =>
        _client.MutationAsync("grill:paymentMethods:create", new { name, type }, ct);

    /// <summary>Cria com todos os campos (tipo, troco, taxa, prazo e conta de recebimento).</summary>
    public Task CreatePaymentMethodAsync(PaymentMethod m, CancellationToken ct = default) =>
        _client.MutationAsync("grill:paymentMethods:create", PaymentMethodArgs(null, m), ct);

    /// <summary>Atualiza todos os campos. Já o overload com (id, name, type, active) mantém os demais valores gravados.</summary>
    public Task UpdatePaymentMethodAsync(PaymentMethod m, CancellationToken ct = default) =>
        _client.MutationAsync("grill:paymentMethods:update", PaymentMethodArgs(m.Id, m), ct);

    private static object PaymentMethodArgs(string? id, PaymentMethod m) => new
    {
        id,
        name = m.Name,
        type = m.Type,
        active = m.Active,
        feePercent = m.FeePercent,
        receiveDays = m.ReceiveDays,
        bankAccountId = string.IsNullOrWhiteSpace(m.BankAccountId) ? null : m.BankAccountId,
        allowsChange = m.AllowsChange,
    };

    public Task UpdatePaymentMethodAsync(string id, string name, string type, bool active, CancellationToken ct = default) =>
        _client.MutationAsync("grill:paymentMethods:update", new { id, name, type, active }, ct);

    public Task ReorderPaymentMethodsAsync(IReadOnlyList<string> ids, CancellationToken ct = default) =>
        _client.MutationAsync("grill:paymentMethods:reorder", new { ids }, ct);

    /// <param name="origins">entrega,retirada,salao,ficha separados por vírgula (vazio = todas).</param>
    /// <param name="turn">manha, almoco, jantar (vazio = o dia todo).</param>
    public async Task<PaymentsReport> GetPaymentsReportAsync(string from, string to, string origins = "", string turn = "",
        bool ignoreCancelled = true, CancellationToken ct = default) =>
        await _client.QueryAsync<PaymentsReport>("grill:reports:paymentsPeriod",
            new { from, to, origins, turn, ignoreCancelled }, ct) ?? new PaymentsReport();

    public async Task<SalesPeriodReport> GetSalesPeriodReportAsync(string from, string to, string origins, string channel, string turn, CancellationToken ct = default) =>
        await _client.QueryAsync<SalesPeriodReport>("grill:reports:salesPeriod", new { from, to, origins, channel, turn }, ct) ?? new SalesPeriodReport();

    /// <param name="account">todas, caixa ou banco.</param>
    public async Task<CashFlowReport> GetCashFlowAsync(int year, string account, bool includeForecast, CancellationToken ct = default) =>
        await _client.QueryAsync<CashFlowReport>("grill:reports:cashFlow", new { year, account, includeForecast }, ct) ?? new CashFlowReport();

    /// <param name="startMonth">Primeiro mês do período, "AAAA-MM".</param>
    /// <param name="months">Quantidade de meses (1 a 12).</param>
    public async Task<DreReport> GetDreAsync(string startMonth, int months, CancellationToken ct = default) =>
        await _client.QueryAsync<DreReport>("grill:reports:dre", new { startMonth, months }, ct) ?? new DreReport();

    public Task<List<SalesDayRow>> GetSalesByDayAsync(int days, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<SalesDayRow>>("grill:reports:sales", new { days }, ct));

    /// <param name="origins">entrega,retirada,salao,ficha separados por vírgula (vazio = todas).</param>
    /// <param name="categories">Categorias marcadas (vazio = todas).</param>
    public async Task<SoldItemsReport> GetSoldItemsReportAsync(string from, string to, string origins, string turn,
        IReadOnlyList<string> categories, bool groupByCategory, bool groupByOptions, CancellationToken ct = default) =>
        await _client.QueryAsync<SoldItemsReport>("grill:reports:soldItems",
            new { from, to, origins, turn, categories, groupByCategory, groupByOptions }, ct) ?? new SoldItemsReport();

    public async Task<DeliveryAreasReport> GetDeliveryAreasReportAsync(string from, string to, string origins = "", string turn = "",
        bool ignoreCancelled = true, CancellationToken ct = default) =>
        await _client.QueryAsync<DeliveryAreasReport>("grill:reports:deliveryAreas",
            new { from, to, origins, turn, ignoreCancelled }, ct) ?? new DeliveryAreasReport();

    /// <param name="sales">"valid" (padrão do servidor), "cancelled" ou "all".</param>
    public Task<List<CouponUsageRow>> GetCouponsReportAsync(string from, string to, string sales = "valid", CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<CouponUsageRow>>("grill:reports:coupons", new { from, to, sales }, ct));

    public Task<List<ConsumedItemRow>> GetConsumedItemsAsync(string from, string to, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<ConsumedItemRow>>("grill:reports:consumedItems", new { from, to }, ct));

    public async Task<FranchiseInfo> GetFranchiseAsync(CancellationToken ct = default) =>
        await _client.QueryAsync<FranchiseInfo>("grill:franchise:units", new { }, ct) ?? new FranchiseInfo();

    public async Task<FranchiseRevenue> GetFranchiseRevenueAsync(string from, string to, string? unit, CancellationToken ct = default) =>
        await _client.QueryAsync<FranchiseRevenue>("grill:franchise:revenue", new { from, to, unit }, ct) ?? new FranchiseRevenue();

    public async Task<FranchiseChannels> GetFranchiseChannelsAsync(string from, string to, string? unit, CancellationToken ct = default) =>
        await _client.QueryAsync<FranchiseChannels>("grill:franchise:channels", new { from, to, unit }, ct) ?? new FranchiseChannels();

    public Task<List<CaixaShift>> GetCaixaShiftsAsync(string from, string to, CancellationToken ct = default) =>
        ListAsync(_client.QueryAsync<List<CaixaShift>>("grill:caixa:list", new { from, to }, ct));

    /// <summary>Apaga um turno fechado e as vendas dele (só administrador).</summary>
    public Task DeleteCaixaShiftAsync(string caixaId, CancellationToken ct = default) =>
        _client.MutationAsync("grill:caixa:delete", new { id = caixaId }, ct);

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
