import { mutation, query } from "./_generated/server";
import { v } from "convex/values";

// ─── Tipo compartilhado dos itens do pedido ───────────────────────────────────
const orderItemValidator = v.object({
  id: v.string(),
  nome: v.string(),
  qtd: v.number(),
  preco: v.number(), // valor em reais (float)
});

// ─── placeOrder ───────────────────────────────────────────────────────────────
// Recebe o pedido vindo do Cardápio Digital (QR Code) e persiste no banco.
export const placeOrder = mutation({
  args: {
    organizationSlug: v.string(), // Mantido para compatibilidade com o frontend
    tableId: v.number(),          // O frontend manda o número da mesa nesta propriedade
    items: v.array(orderItemValidator),
  },
  handler: async (ctx, args) => {
    const { organizationSlug, tableId: tableNumber, items } = args;

    if (items.length === 0) {
      throw new Error("O pedido deve conter pelo menos um item.");
    }

    // Calcula o total do pedido
    const orderTotal = items.reduce((sum, item) => sum + item.preco * item.qtd, 0);

    // 1. Busca a mesa no banco
    const table = await ctx.db
      .query("grill_tables")
      .withIndex("by_slug_table", (q) =>
        q.eq("organizationSlug", organizationSlug).eq("tableNumber", tableNumber)
      )
      .unique();

    let dbTableId;

    if (!table) {
      // Cria a mesa caso não exista
      dbTableId = await ctx.db.insert("grill_tables", {
        organizationSlug,
        tableNumber,
        status: "ocupada",
        currentTotal: orderTotal,
      });
    } else {
      dbTableId = table._id;
      // Atualiza o status e soma o valor
      await ctx.db.patch(dbTableId, {
        status: "ocupada",
        currentTotal: table.currentTotal + orderTotal,
      });
    }

    // 2. Insere o pedido
    const orderId = await ctx.db.insert("grill_orders", {
      tableId: dbTableId,
      items,
      status: "preparando",
      createdAt: Date.now(),
    });

    return {
      success: true,
      orderId,
      message: "Pedido recebido pela cozinha com sucesso!",
    };
  },
});

// ─── getActiveOrders ──────────────────────────────────────────────────────────
// Retorna todos os pedidos cujo status seja diferente de "pago", ordenados pelos mais recentes.
export const getActiveOrders = query({
  args: {
    organizationSlug: v.string(), // Opcional: filtrando pela organização para multi-tenancy
  },
  handler: async (ctx, args) => {
    // 1. Pega as mesas da organização
    const tables = await ctx.db
      .query("grill_tables")
      .withIndex("by_slug_table", (q) => q.eq("organizationSlug", args.organizationSlug))
      .collect();
    
    const tableMap = new Map(tables.map((t) => [t._id, t]));

    // 2. Busca todos os pedidos ativos (status "preparando" ou "entregue")
    const orderDocs = await ctx.db
      .query("grill_orders")
      .filter((q) => q.neq(q.field("status"), "pago"))
      .collect();

    // 3. Faz o join com as mesas (filtrando apenas mesas da organização atual)
    const activeOrders = [];
    for (const order of orderDocs) {
      const table = tableMap.get(order.tableId);
      if (table) {
        activeOrders.push({
          ...order,
          tableNumber: table.tableNumber,
        });
      }
    }

    // Ordena do mais recente para o mais antigo
    activeOrders.sort((a, b) => b.createdAt - a.createdAt);

    return activeOrders;
  },
});

// ─── getTables ────────────────────────────────────────────────────────────────
// Retorna o status de todas as mesas em tempo real.
export const getTables = query({
  args: {
    organizationSlug: v.string(),
  },
  handler: async (ctx, args) => {
    const tables = await ctx.db
      .query("grill_tables")
      .withIndex("by_slug_table", (q) => q.eq("organizationSlug", args.organizationSlug))
      .collect();
      
    // Ordena pelas mesas em ordem numérica
    return tables.sort((a, b) => a.tableNumber - b.tableNumber);
  },
});

// ─── openTable ────────────────────────────────────────────────────────────────
// Abre uma mesa (muda status para ocupada)
export const openTable = mutation({
  args: {
    organizationSlug: v.string(),
    tableNumber: v.number(),
    waiterName: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const { organizationSlug, tableNumber, waiterName } = args;

    const table = await ctx.db
      .query("grill_tables")
      .withIndex("by_slug_table", (q) =>
        q.eq("organizationSlug", organizationSlug).eq("tableNumber", tableNumber)
      )
      .unique();

    if (!table) {
      await ctx.db.insert("grill_tables", {
        organizationSlug,
        tableNumber,
        status: "ocupada",
        currentTotal: 0,
        waiterName,
      });
    } else {
      if (table.status !== "livre") {
        throw new Error("Mesa já está aberta ou em fechamento.");
      }
      await ctx.db.patch(table._id, {
        status: "ocupada",
        currentTotal: 0,
        waiterName,
      });
    }

    return { success: true };
  },
});

// ─── closeTable ───────────────────────────────────────────────────────────────
// Fecha uma mesa (muda status para livre, zera total, marca pedidos como pagos)
export const closeTable = mutation({
  args: {
    organizationSlug: v.string(),
    tableNumber: v.number(),
  },
  handler: async (ctx, args) => {
    const { organizationSlug, tableNumber } = args;

    const table = await ctx.db
      .query("grill_tables")
      .withIndex("by_slug_table", (q) =>
        q.eq("organizationSlug", organizationSlug).eq("tableNumber", tableNumber)
      )
      .unique();

    if (!table) {
      throw new Error("Mesa não encontrada.");
    }

    // 1. Zera a mesa e libera
    await ctx.db.patch(table._id, {
      status: "livre",
      currentTotal: 0,
      waiterName: undefined,
    });

    // 2. Marca todos os pedidos da mesa como "pago"
    const activeOrders = await ctx.db
      .query("grill_orders")
      .withIndex("by_table", (q) => q.eq("tableId", table._id))
      .filter((q) => q.neq(q.field("status"), "pago"))
      .collect();

    for (const order of activeOrders) {
      await ctx.db.patch(order._id, { status: "pago" });
    }

    return { success: true };
  },
});
