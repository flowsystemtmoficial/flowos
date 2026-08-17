// @ts-nocheck
import { v } from "convex/values";
import { action, internalMutation, internalQuery, mutation, query } from "./_generated/server";
import { api, internal } from "./_generated/api";
import type { Id } from "./_generated/dataModel";
import { resolveStaticPix } from "./lib/staticPix";
import { assertRateLimit } from "./lib/rateLimit";
import { getAuthAdminCTId, getUserId, assertStoreEnabled, isStoreEnabled } from "./utils";
import { resolveCtFromHostname } from "./lib/ctHostname";
import { resolveStorageRefUrl } from "./lib/storageUrl";

function assertPositiveInteger(value: number, fieldName: string) {
  if (!Number.isFinite(value) || Math.floor(value) !== value || value <= 0) {
    throw new Error(`${fieldName} deve ser um inteiro positivo.`);
  }
}

function centsToReais(cents: number): number {
  return Math.round(cents) / 100;
}

/** Produto visível na loja pública: ativo e com estoque (>0 ou sem controle). */
function isStoreProductPubliclyAvailable(product: { stockQty?: number }): boolean {
  if (product.stockQty == null) return true;
  const stock = Number(product.stockQty);
  return Number.isFinite(stock) && stock > 0;
}

async function getStudentStoreOrderAccess(
  ctx: { db: any },
  token: string,
  order: { ctId: Id<"cts">; buyerUserId?: Id<"users">; buyerStudentId?: Id<"members"> },
) {
  const user = await getUserId(ctx, token);
  const member = await ctx.db
    .query("members")
    .withIndex("by_userId", (q: any) => q.eq("userId", user._id))
    .first();

  const effectiveCtId = user.ctId ?? member?.ctId;
  if (!effectiveCtId || effectiveCtId !== order.ctId) {
    return null;
  }

  const ownsOrder =
    order.buyerUserId === user._id || (member != null && order.buyerStudentId === member._id);

  if (!ownsOrder) {
    return null;
  }

  return { user, member };
}

async function assertPublicGuestOrderAccess(
  ctx: { db: any },
  order: {
    _id: Id<"storeOrders">;
    ctId: Id<"cts">;
    buyerUserId?: Id<"users">;
    guestEmail?: string;
    status: string;
  },
  guestEmail: string,
) {
  if (!(await isStoreEnabled(ctx, order.ctId))) {
    throw new Error("Loja indisponível.");
  }
  if (order.buyerUserId) {
    throw new Error("Use o portal do aluno para este pedido.");
  }
  const provided = guestEmail.trim().toLowerCase();
  const expected = (order.guestEmail ?? "").trim().toLowerCase();
  if (!provided || provided !== expected) {
    throw new Error("Não foi possível validar o pedido. Confira o email usado na compra.");
  }
  if (order.status !== "pending_payment") {
    throw new Error("Este pedido já foi processado.");
  }
}

const MAX_STORE_LOOKUP_RESULTS = 8;

type StoreProductDoc = {
  imageStorageId?: Id<"_storage">;
  imageStorageIds?: Id<"_storage">[];
};

function getProductImageStorageIds(product: StoreProductDoc): Id<"_storage">[] {
  if (product.imageStorageIds?.length) return product.imageStorageIds;
  if (product.imageStorageId) return [product.imageStorageId];
  return [];
}

async function resolveProductImageUrls(
  ctx: any,
  product: StoreProductDoc & { imageUrl?: string },
): Promise<{ imageUrls: string[]; imageUrl: string | undefined }> {
  const imageUrls: string[] = [];

  // Prioritize explicit external URL
  if (product.imageUrl) {
    imageUrls.push(product.imageUrl);
  }

  const ids = getProductImageStorageIds(product);
  for (const id of ids) {
    try {
      const url = (await resolveStorageRefUrl(ctx, id)) ?? undefined;
      if (url) imageUrls.push(url);
    } catch {
      /* storage id inválido */
    }
  }
  return { imageUrls, imageUrl: imageUrls[0] };
}

function normalizeNameForSearch(name: string): string {
  return name
    .trim()
    .toLowerCase()
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "");
}

async function createOrderCore(
  ctx: any,
  args: {
    token?: string;
    ctId: Id<"cts">;
    guest?: { name: string; email: string; phone: string };
    buyerStudentId?: Id<"members">;
    items: Array<{ productId: Id<"storeProducts">; qty: number }>;
  },
  options?: { cashPending?: boolean },
): Promise<{
  orderId: Id<"storeOrders">;
  paymentId: Id<"payments">;
  totalAmountCents: number;
  expectedAmount: number;
  guestName: string;
  guestEmail: string;
  guestPhone: string;
}> {
  if (args.items.length === 0) throw new Error("Carrinho vazio.");

  const ct = await ctx.db.get(args.ctId);
  if (!ct) throw new Error("CT não encontrado.");
  await assertStoreEnabled(ctx, args.ctId);

  let buyerUserId: Id<"users"> | undefined;
  let buyerStudentId: Id<"members"> | undefined;
  let guestName: string | undefined;
  let guestEmail: string | undefined;
  let guestPhone: string | undefined;

  if (args.token) {
    const user = await getUserId(ctx, args.token);
    if (!user.ctId || user.ctId !== args.ctId) {
      throw new Error("Acesso negado para comprar neste CT.");
    }
    buyerUserId = user._id;

    const student = await ctx.db
      .query("members")
      .withIndex("by_userId", (q: any) => q.eq("userId", user._id))
      .first();
    if (student) buyerStudentId = student._id;

    // Snapshot do comprador para suportar checkout Pix sem novos lookups.
    guestName = user.name?.trim() || student?.name?.trim() || "Cliente";
    guestEmail = user.email?.trim();
    guestPhone = student?.phone?.trim() || "00000000000";
    if (!guestEmail) throw new Error("Email do comprador ausente.");
  } else {
    if (args.buyerStudentId) {
      const student = await ctx.db.get(args.buyerStudentId);
      if (!student || student.ctId !== args.ctId) {
        throw new Error("Aluno não encontrado nesta academia.");
      }
      buyerStudentId = student._id;

      let email = student.email?.trim();
      const phone = student.phone?.trim();
      if (student.userId) {
        const user = await ctx.db.get(student.userId);
        if (!email && user?.email) email = user.email.trim();
      }

      const guest = args.guest;
      guestName = student.name.trim() || guest?.name?.trim() || "";
      guestEmail = email || guest?.email?.trim() || "";
      guestPhone = phone || guest?.phone?.trim() || "";
    } else {
      const guest = args.guest;
      if (!guest) {
        throw new Error("Dados do comprador são obrigatórios para checkout público.");
      }
      guestName = guest.name.trim();
      guestEmail = guest.email.trim();
      guestPhone = guest.phone.trim();
    }

    if (!guestName) throw new Error("Nome é obrigatório.");
    if (!guestEmail) throw new Error("Email é obrigatório.");
    if (!guestPhone) throw new Error("Telefone é obrigatório.");
  }

  const now = Date.now();

  // Calcula total no backend (fonte da verdade).
  const productIds = args.items.map((i) => i.productId);
  const products = await Promise.all(productIds.map((id) => ctx.db.get(id)));

  const productById = new Map<Id<"storeProducts">, NonNullable<(typeof products)[number]>>();
  for (let i = 0; i < products.length; i++) {
    const p = products[i];
    const id = productIds[i];
    if (!p || p.ctId !== args.ctId) throw new Error("Produto inválido no carrinho.");
    if (!p.active) throw new Error(`Produto indisponível: ${p.name}`);
    if ((p as any).stockQty != null && Number((p as any).stockQty) <= 0) {
      throw new Error(`Produto sem estoque: ${p.name}`);
    }
    productById.set(id, p);
  }

  let totalAmountCents = 0;
  const normalizedItems = args.items.map((it) => {
    assertPositiveInteger(it.qty, "qty");
    const product = productById.get(it.productId);
    if (!product) throw new Error("Produto inválido no carrinho.");
    const stockQty = Number((product as any).stockQty ?? 0);
    if (!Number.isFinite(stockQty) || stockQty < it.qty) {
      throw new Error(`Estoque insuficiente: ${product.name}`);
    }
    const unitPriceCents = product.priceCents;
    const subtotalCents = unitPriceCents * it.qty;
    totalAmountCents += subtotalCents;
    return {
      productId: it.productId,
      qty: Math.floor(it.qty),
      unitPriceCents,
      subtotalCents,
    };
  });

  // Debita estoque após validações (mesma mutation = transação).
  for (const it of normalizedItems) {
    const product = productById.get(it.productId)!;
    const current = Number((product as any).stockQty ?? 0);
    const next = current - it.qty;
    if (next < 0) throw new Error(`Estoque insuficiente: ${product.name}`);
    await ctx.db.patch(product._id, { stockQty: next, updatedAt: Date.now() });
  }

  assertPositiveInteger(totalAmountCents, "totalAmountCents");

  const orderId: Id<"storeOrders"> = await ctx.db.insert("storeOrders", {
    ctId: args.ctId,
    buyerUserId,
    buyerStudentId,
    guestName,
    guestEmail,
    guestPhone,
    status: "pending_payment",
    fulfillment: "pickup",
    totalAmountCents,
    createdAt: now,
    updatedAt: now,
  });

  for (const it of normalizedItems) {
    await ctx.db.insert("storeOrderItems", {
      ctId: args.ctId,
      orderId,
      productId: it.productId,
      qty: it.qty,
      unitPriceCents: it.unitPriceCents,
      subtotalCents: it.subtotalCents,
      createdAt: now,
    });
  }

  const expectedAmount = centsToReais(totalAmountCents);
  const dueDate = new Date().toISOString().slice(0, 10);
  const paymentId: Id<"payments"> = await ctx.db.insert("payments", {
    ctId: args.ctId,
    studentId: buyerStudentId,
    referenceMonth: dueDate,
    type: "store",
    expectedAmount,
    paidAmount: 0,
    dueDate,
    status: "pending",
    paymentMethod: undefined,
    createdAt: now,
    updatedAt: now,
  });

  await ctx.db.patch(orderId, { paymentId, updatedAt: Date.now() });

  await ctx.scheduler.runAfter(0, internal.notifications.notifyAdminsOfNewStoreOrder, {
    ctId: args.ctId,
    orderId,
    buyerName: guestName ?? "Cliente",
    totalAmountCents,
    cashPending: options?.cashPending ?? false,
  });

  return {
    orderId,
    paymentId,
    totalAmountCents,
    expectedAmount,
    guestName: guestName ?? "",
    guestEmail: guestEmail ?? "",
    guestPhone: guestPhone ?? "",
  };
}

export const isStoreEnabledQuery = query({
  args: { ctId: v.id("cts") },
  handler: async (ctx, args) => isStoreEnabled(ctx, args.ctId),
});

export const listPublicProducts = query({
  args: {
    ctId: v.id("cts"),
    token: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    if (!(await isStoreEnabled(ctx, args.ctId))) return [];
    const products = await ctx.db
      .query("storeProducts")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .filter((q) => q.neq(q.field("active"), false))
      .collect();

    return await Promise.all(
      products.map(async (p) => {
        const { imageUrls, imageUrl } = await resolveProductImageUrls(ctx, p as any);
        return { ...p, imageUrls, imageUrl };
      }),
    );
  },
});

export const getPublicProduct = query({
  args: {
    ctId: v.id("cts"),
    productId: v.id("storeProducts"),
  },
  handler: async (ctx, args) => {
    if (!(await isStoreEnabled(ctx, args.ctId))) return null;

    const product = await ctx.db.get(args.productId);
    if (!product) return null;
    if (product.ctId !== args.ctId) return null;
    if (product.active === false) return null;
    if (!isStoreProductPubliclyAvailable(product)) return null;

    const { imageUrls, imageUrl } = await resolveProductImageUrls(ctx, product);

    return { ...product, imageUrls, imageUrl };
  },
});

function formatProductPrice(priceCents: number): string {
  return (priceCents / 100).toLocaleString("pt-BR", {
    style: "currency",
    currency: "BRL",
  });
}

function buildProductSocialDescription(product: {
  name: string;
  description?: string;
  priceCents: number;
}): string {
  const price = formatProductPrice(product.priceCents);
  const desc = product.description?.trim();
  if (desc) {
    const truncated = desc.length > 160 ? `${desc.slice(0, 157)}...` : desc;
    return `${truncated} · ${price}`;
  }
  return `${price} — ${product.name.trim()}`;
}

async function resolveCtLogoUrl(
  ctx: any,
  logo: string | undefined,
): Promise<string | null> {
  if (!logo) return null;
  if (logo.startsWith("http://") || logo.startsWith("https://")) return logo;
  try {
    return (await resolveStorageRefUrl(ctx, logo)) ?? null;
  } catch {
    return null;
  }
}

/** Metadados Open Graph para compartilhamento de produto (WhatsApp, etc.). */
export const getProductSocialPreviewByHostname = query({
  args: {
    hostname: v.string(),
    productId: v.id("storeProducts"),
  },
  returns: v.union(
    v.object({
      title: v.string(),
      description: v.string(),
      image: v.union(v.string(), v.null()),
      siteName: v.string(),
    }),
    v.null(),
  ),
  handler: async (ctx, args) => {
    const ct = await resolveCtFromHostname(ctx, args.hostname);
    if (!ct) return null;
    if (!(await isStoreEnabled(ctx, ct._id))) return null;

    const product = await ctx.db.get(args.productId);
    if (!product) return null;
    if (product.ctId !== ct._id) return null;
    if (product.active === false) return null;
    if (!isStoreProductPubliclyAvailable(product)) return null;

    const { imageUrls, imageUrl } = await resolveProductImageUrls(ctx, product);
    let image: string | null = imageUrls[0] ?? imageUrl ?? null;
    if (!image) {
      image = await resolveCtLogoUrl(ctx, ct.logo);
    }

    const siteName = ct.name?.trim() || "Loja";

    return {
      title: product.name.trim(),
      description: buildProductSocialDescription(product),
      image,
      siteName,
    };
  },
});

export const lookupStudentsForStore = query({
  args: {
    ctId: v.id("cts"),
    name: v.string(),
  },
  handler: async (ctx, args) => {
    if (!(await isStoreEnabled(ctx, args.ctId))) {
      return { error: "store_disabled" as const, matches: [] };
    }

    const needle = normalizeNameForSearch(args.name);
    if (needle.length < 2) {
      return { error: "name_too_short" as const, matches: [] };
    }

    const students = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .collect();

    const matches = [];
    for (const student of students) {
      if (!normalizeNameForSearch(student.name).includes(needle)) continue;

      let categoryLabel: string | undefined;
      if (student.categoryId) {
        const category = await ctx.db.get(student.categoryId);
        categoryLabel = category?.name;
      }

      matches.push({
        studentId: student._id,
        displayName: student.name,
        categoryLabel,
        studentStatus: student.studentStatus,
      });

      if (matches.length >= MAX_STORE_LOOKUP_RESULTS) break;
    }

    return { error: null, matches };
  },
});

export const listAdminProducts = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    await assertStoreEnabled(ctx, ctId);
    const products = await ctx.db
      .query("storeProducts")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .filter((q) => q.neq(q.field("active"), false))
      .order("desc")
      .collect();

    return await Promise.all(
      products.map(async (p) => {
        const { imageUrls, imageUrl } = await resolveProductImageUrls(ctx, p);
        return { ...p, imageUrls, imageUrl };
      }),
    );
  },
});

export const getAdminProduct = query({
  args: {
    token: v.string(),
    productId: v.id("storeProducts"),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    await assertStoreEnabled(ctx, ctId);
    const product = await ctx.db.get(args.productId);
    if (!product || product.ctId !== ctId) return null;

    const { imageUrls, imageUrl } = await resolveProductImageUrls(ctx, product);
    return { ...product, imageUrls, imageUrl };
  },
});

export const listAdminOrders = query({
  args: {
    token: v.string(),
    status: v.optional(
      v.union(v.literal("pending_payment"), v.literal("paid"), v.literal("cancelled")),
    ),
    limit: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    await assertStoreEnabled(ctx, ctId);
    const limit = Math.max(1, Math.min(200, Math.floor(args.limit ?? 50)));

    const rows = args.status
      ? await ctx.db
          .query("storeOrders")
          .withIndex("by_ct_status", (q) => q.eq("ctId", ctId).eq("status", args.status!))
          .order("desc")
          .take(limit)
      : await ctx.db
          .query("storeOrders")
          .withIndex("by_ct", (q) => q.eq("ctId", ctId))
          .order("desc")
          .take(limit);

    return rows;
  },
});

export const getAdminOrder = query({
  args: {
    token: v.string(),
    orderId: v.id("storeOrders"),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    await assertStoreEnabled(ctx, ctId);
    const order = await ctx.db.get(args.orderId);
    if (!order || order.ctId !== ctId) return null;

    const items = await ctx.db
      .query("storeOrderItems")
      .withIndex("by_order", (q) => q.eq("orderId", args.orderId))
      .collect();

    const products = await Promise.all(items.map((it) => ctx.db.get(it.productId)));
    const productById = new Map(items.map((it, idx) => [it.productId, products[idx]] as const));

    const payment = order.paymentId ? await ctx.db.get(order.paymentId) : null;

    return {
      ...order,
      payment,
      items: items.map((it) => ({
        ...it,
        product: productById.get(it.productId),
      })),
    };
  },
});

export const upsertProduct = mutation({
  args: {
    token: v.string(),
    id: v.optional(v.id("storeProducts")),
    name: v.string(),
    description: v.optional(v.string()),
    priceCents: v.number(),
    imageUrl: v.optional(v.string()),
    imageStorageId: v.optional(v.id("_storage")),
    imageStorageIds: v.optional(v.array(v.id("_storage"))),
    stockQty: v.number(),
    active: v.boolean(),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    await assertStoreEnabled(ctx, ctId);
    if (!args.name.trim()) throw new Error("Nome do produto é obrigatório.");
    assertPositiveInteger(args.priceCents, "priceCents");
    if (
      !Number.isFinite(args.stockQty) ||
      Math.floor(args.stockQty) !== args.stockQty ||
      args.stockQty < 0
    ) {
      throw new Error("Quantidade deve ser um inteiro maior ou igual a 0.");
    }

    const imageStorageIds =
      args.imageStorageIds !== undefined
        ? args.imageStorageIds
        : args.imageStorageId
          ? [args.imageStorageId]
          : undefined;

    const now = Date.now();
    const patch = {
      name: args.name.trim(),
      description: args.description?.trim() || undefined,
      priceCents: Math.floor(args.priceCents),
      imageUrl: args.imageUrl?.trim() || undefined,
      imageStorageIds: imageStorageIds?.length ? imageStorageIds : undefined,
      imageStorageId: imageStorageIds?.[0],
      stockQty: Math.floor(args.stockQty),
      active: args.active,
      updatedAt: now,
    };

    if (args.id) {
      const existing = await ctx.db.get(args.id);
      if (!existing || existing.ctId !== ctId) {
        throw new Error("Produto não encontrado ou sem permissão.");
      }
      await ctx.db.patch(args.id, patch);
      return args.id;
    }

    return await ctx.db.insert("storeProducts", {
      ctId,
      ...patch,
      createdAt: now,
    });
  },
});

export const deleteProduct = mutation({
  args: {
    token: v.string(),
    productId: v.id("storeProducts"),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    await assertStoreEnabled(ctx, ctId);
    const product = await ctx.db.get(args.productId);
    if (!product || product.ctId !== ctId) {
      throw new Error("Produto não encontrado ou sem permissão.");
    }

    await ctx.db.patch(args.productId, {
      active: false,
      updatedAt: Date.now(),
    });
    return null;
  },
});

export const createOrder = mutation({
  args: {
    token: v.optional(v.string()),
    ctId: v.id("cts"),
    guest: v.optional(
      v.object({
        name: v.string(),
        email: v.string(),
        phone: v.string(),
      }),
    ),
    buyerStudentId: v.optional(v.id("members")),
    items: v.array(
      v.object({
        productId: v.id("storeProducts"),
        qty: v.number(),
      }),
    ),
  },
  handler: async (ctx, args) => {
    return await createOrderCore(ctx, {
      token: args.token,
      ctId: args.ctId,
      guest: args.guest,
      buyerStudentId: args.buyerStudentId,
      items: args.items,
    });
  },
});

export const createAdminStoreOrder = mutation({
  args: {
    token: v.string(),
    buyerStudentId: v.id("members"),
    items: v.array(
      v.object({
        productId: v.id("storeProducts"),
        qty: v.number(),
      }),
    ),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    await assertStoreEnabled(ctx, ctId);

    const student = await ctx.db.get(args.buyerStudentId);
    if (!student || student.ctId !== ctId) {
      throw new Error("Aluno não encontrado nesta academia.");
    }

    let email = student.email?.trim();
    const phone = student.phone?.trim();
    if (student.userId) {
      const user = await ctx.db.get(student.userId);
      if (!email && user?.email) email = user.email.trim();
    }

    const fallbackEmail = email || "financeiro@fightflow.com.br";
    const fallbackPhone = phone || "55000000000";

    return await createOrderCore(ctx, {
      ctId,
      buyerStudentId: args.buyerStudentId,
      items: args.items,
      guest: {
        name: student.name,
        email: fallbackEmail,
        phone: fallbackPhone,
      },
    });
  },
});

export const getStudentStoreOrder = query({
  args: {
    token: v.string(),
    orderId: v.id("storeOrders"),
  },
  handler: async (ctx, args) => {
    const order = await ctx.db.get(args.orderId);
    if (!order) return null;
    if (!(await isStoreEnabled(ctx, order.ctId))) return null;

    const access = await getStudentStoreOrderAccess(ctx, args.token, order);
    if (!access) return null;

    const items = await ctx.db
      .query("storeOrderItems")
      .withIndex("by_order", (q) => q.eq("orderId", args.orderId))
      .collect();

    const products = await Promise.all(items.map((it) => ctx.db.get(it.productId)));
    const productById = new Map(items.map((it, idx) => [it.productId, products[idx]] as const));

    const payment = order.paymentId ? await ctx.db.get(order.paymentId) : null;

    return {
      ...order,
      payment,
      items: items.map((it) => ({
        ...it,
        product: productById.get(it.productId),
      })),
    };
  },
});

export const markStudentStoreOrderPix = mutation({
  args: {
    token: v.string(),
    orderId: v.id("storeOrders"),
  },
  handler: async (ctx, args) => {
    const order = await ctx.db.get(args.orderId);
    if (!order) throw new Error("Pedido não encontrado.");
    if (!(await isStoreEnabled(ctx, order.ctId))) throw new Error("Loja indisponível.");

    const access = await getStudentStoreOrderAccess(ctx, args.token, order);
    if (!access) throw new Error("Acesso negado para este pedido.");

    if (!order.paymentId) throw new Error("Pagamento não encontrado.");
    const payment = await ctx.db.get(order.paymentId);
    if (!payment || payment.ctId !== order.ctId) {
      throw new Error("Pagamento não encontrado.");
    }
    if (payment.status !== "pending") return { success: true as const };
    if (payment.type !== "store") throw new Error("Pagamento inválido.");

    await ctx.db.patch(order.paymentId, {
      paymentMethod: "pix",
      updatedAt: Date.now(),
    });

    return { success: true as const };
  },
});

export const markPublicStoreOrderPix = mutation({
  args: {
    orderId: v.id("storeOrders"),
    guestEmail: v.string(),
  },
  returns: v.object({ success: v.literal(true) }),
  handler: async (ctx, args) => {
    const order = await ctx.db.get(args.orderId);
    if (!order) throw new Error("Pedido não encontrado.");

    await assertPublicGuestOrderAccess(ctx, order, args.guestEmail);

    if (!order.paymentId) throw new Error("Pagamento não encontrado.");
    const payment = await ctx.db.get(order.paymentId);
    if (!payment || payment.ctId !== order.ctId) {
      throw new Error("Pagamento não encontrado.");
    }
    if (payment.status !== "pending") return { success: true as const };
    if (payment.type !== "store") throw new Error("Pagamento inválido.");

    await ctx.db.patch(order.paymentId, {
      paymentMethod: "pix",
      updatedAt: Date.now(),
    });

    return { success: true as const };
  },
});

export const generatePublicStoreProofUploadUrl = mutation({
  args: {
    ctId: v.id("cts"),
    orderId: v.id("storeOrders"),
    guestEmail: v.string(),
  },
  returns: v.string(),
  handler: async (ctx, args) => {
    const order = await ctx.db.get(args.orderId);
    if (!order || order.ctId !== args.ctId) {
      throw new Error("Pedido não encontrado.");
    }

    await assertPublicGuestOrderAccess(ctx, order, args.guestEmail);

    await assertRateLimit(ctx, `public-upload:store-order:${args.ctId}`, {
      maxPerWindow: 20,
      message: "Limite de uploads atingido. Tente novamente em alguns minutos.",
    });

    return await ctx.storage.generateUploadUrl();
  },
});

export const getPublicOrder = query({
  args: {
    orderId: v.id("storeOrders"),
    ctId: v.optional(v.id("cts")),
    guestEmail: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const order = await ctx.db.get(args.orderId);
    if (!order) return null;
    if (args.ctId && order.ctId !== args.ctId) return null;
    if (!(await isStoreEnabled(ctx, order.ctId))) return null;

    // Proteção simples para checkout público: exige guestEmail quando pedido não é de usuário logado.
    if (!order.buyerUserId) {
      const provided = (args.guestEmail ?? "").trim().toLowerCase();
      const expected = (order.guestEmail ?? "").trim().toLowerCase();
      if (!provided || provided !== expected) return null;
    }

    const items = await ctx.db
      .query("storeOrderItems")
      .withIndex("by_order", (q) => q.eq("orderId", args.orderId))
      .collect();

    const products = await Promise.all(items.map((it) => ctx.db.get(it.productId)));
    const productById = new Map(items.map((it, idx) => [it.productId, products[idx]] as const));

    const payment = order.paymentId ? await ctx.db.get(order.paymentId) : null;

    return {
      ...order,
      payment,
      items: items.map((it) => ({
        ...it,
        product: productById.get(it.productId),
      })),
    };
  },
});

export const getStorePixPreview = query({
  args: {
    ctId: v.id("cts"),
    amount: v.number(),
  },
  handler: async (ctx, args) => {
    if (!(await isStoreEnabled(ctx, args.ctId))) {
      return {
        hasStaticPix: false,
        pixError: "Loja indisponível.",
      };
    }
    const ct = await ctx.db.get(args.ctId);
    if (!ct) {
      return {
        hasStaticPix: false,
        pixError: "Academia não encontrada.",
      };
    }
    return resolveStaticPix(null, ct, args.amount, {
      notConfiguredMessage:
        "Pix ainda não configurado. Pague em dinheiro no local ou fale com a academia.",
    });
  },
});

export const internalPreparePixForOrder = internalQuery({
  args: {
    token: v.optional(v.string()),
    orderId: v.id("storeOrders"),
    guestEmail: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const order = await ctx.db.get(args.orderId);
    if (!order) throw new Error("Pedido não encontrado.");
    if (!(await isStoreEnabled(ctx, order.ctId))) throw new Error("Loja indisponível.");
    if (order.status !== "pending_payment") {
      throw new Error("Este pedido já foi processado.");
    }

    if (args.token) {
      const access = await getStudentStoreOrderAccess(ctx, args.token, order);
      if (!access) {
        throw new Error("Acesso negado para este pedido.");
      }
    } else if (order.buyerUserId) {
      throw new Error("Autenticação necessária para gerar o Pix deste pedido.");
    } else {
      const provided = (args.guestEmail ?? "").trim().toLowerCase();
      const expected = (order.guestEmail ?? "").trim().toLowerCase();
      if (!provided || provided !== expected) {
        throw new Error("Não foi possível validar o pedido.");
      }
    }

    const payment = order.paymentId ? await ctx.db.get(order.paymentId) : null;
    if (!payment || payment.ctId !== order.ctId) {
      throw new Error("Pagamento não encontrado.");
    }
    if (payment.status !== "pending") {
      throw new Error("Este pagamento já foi processado.");
    }
    if (payment.type !== "store") {
      throw new Error("Pagamento inválido.");
    }

    const ct = await ctx.db.get(order.ctId);
    const staticPix = resolveStaticPix(null, ct, payment.expectedAmount, {
      notConfiguredMessage:
        "Pix ainda não configurado. Pague em dinheiro no local ou fale com a academia.",
    });

    return {
      paymentId: payment._id,
      expectedAmount: payment.expectedAmount,
      ...staticPix,
    };
  },
});

export const internalMarkStorePaymentPix = internalMutation({
  args: { paymentId: v.id("payments") },
  handler: async (ctx, args) => {
    const payment = await ctx.db.get(args.paymentId);
    if (!payment) throw new Error("Pagamento não encontrado.");
    await ctx.db.patch(args.paymentId, {
      paymentMethod: "pix",
      updatedAt: Date.now(),
    });
  },
});

export const generatePixForOrder = action({
  args: {
    token: v.optional(v.string()),
    orderId: v.id("storeOrders"),
    guestEmail: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const prepared = await ctx.runQuery(internal.store.internalPreparePixForOrder, {
      token: args.token,
      orderId: args.orderId,
      guestEmail: args.guestEmail,
    });

    if (!prepared.hasStaticPix || prepared.pixError) {
      return {
        qr_code: prepared.pixQrCode ?? "",
        pixError:
          prepared.pixError ??
          "Pix indisponível. Pague em dinheiro no local ou fale com a academia.",
        hasStaticPix: prepared.hasStaticPix,
      };
    }

    await ctx.runMutation(internal.store.internalMarkStorePaymentPix, {
      paymentId: prepared.paymentId,
    });

    return {
      qr_code: prepared.pixQrCode ?? "",
      hasStaticPix: true,
    };
  },
});

export const createCashOrder = mutation({
  args: {
    ctId: v.id("cts"),
    guest: v.object({
      name: v.string(),
      email: v.string(),
      phone: v.string(),
    }),
    buyerStudentId: v.optional(v.id("members")),
    items: v.array(
      v.object({
        productId: v.id("storeProducts"),
        qty: v.number(),
      }),
    ),
  },
  returns: v.object({
    orderId: v.id("storeOrders"),
    paymentId: v.id("payments"),
    totalAmountCents: v.number(),
    expectedAmount: v.number(),
    guestName: v.string(),
    guestEmail: v.string(),
    guestPhone: v.string(),
  }),
  handler: async (ctx, args) => {
    const {
      orderId,
      paymentId,
      totalAmountCents,
      expectedAmount,
      guestName,
      guestEmail,
      guestPhone,
    } = await createOrderCore(
      ctx,
      {
        ctId: args.ctId,
        guest: args.guest,
        buyerStudentId: args.buyerStudentId,
        items: args.items,
      },
      { cashPending: true },
    );

    const payment = await ctx.db.get(paymentId);
    if (!payment) throw new Error("Pagamento não encontrado.");

    await ctx.db.patch(paymentId, {
      paymentMethod: "cash",
      cashApprovalStatus: "pending",
      updatedAt: Date.now(),
    });

    return {
      orderId,
      paymentId,
      totalAmountCents,
      expectedAmount,
      guestName,
      guestEmail,
      guestPhone,
    };
  },
});

export const submitStudentStoreOrderPixProof = mutation({
  args: {
    token: v.string(),
    orderId: v.id("storeOrders"),
    paymentProofStorageId: v.id("_storage"),
  },
  returns: v.object({ success: v.literal(true) }),
  handler: async (ctx, args) => {
    const order = await ctx.db.get(args.orderId);
    if (!order) throw new Error("Pedido não encontrado.");
    if (!(await isStoreEnabled(ctx, order.ctId))) {
      throw new Error("Loja indisponível.");
    }

    const access = await getStudentStoreOrderAccess(ctx, args.token, order);
    if (!access) throw new Error("Acesso negado para este pedido.");

    if (order.status !== "pending_payment") {
      throw new Error("Este pedido já foi processado.");
    }
    if (!order.paymentId) throw new Error("Pagamento não encontrado.");

    const payment = await ctx.db.get(order.paymentId);
    if (!payment || payment.ctId !== order.ctId) {
      throw new Error("Pagamento não encontrado.");
    }
    if (payment.status !== "pending") {
      throw new Error("Este pagamento já foi processado.");
    }
    if (payment.type !== "store") {
      throw new Error("Pagamento inválido.");
    }

    await ctx.db.patch(order.paymentId, {
      paymentMethod: "pix",
      paymentProofStorageId: args.paymentProofStorageId,
      notes: "Pix manual — comprovante anexado na loja do aluno.",
      updatedAt: Date.now(),
    });

    return { success: true as const };
  },
});

export const submitStoreOrderPixProof = mutation({
  args: {
    ctId: v.id("cts"),
    orderId: v.id("storeOrders"),
    paymentId: v.id("payments"),
    guestEmail: v.string(),
    paymentProofStorageId: v.id("_storage"),
  },
  returns: v.object({ success: v.literal(true) }),
  handler: async (ctx, args) => {
    if (!(await isStoreEnabled(ctx, args.ctId))) {
      throw new Error("Loja indisponível.");
    }

    const order = await ctx.db.get(args.orderId);
    if (!order || order.ctId !== args.ctId) {
      throw new Error("Pedido não encontrado.");
    }
    if (order.status !== "pending_payment") {
      throw new Error("Este pedido já foi processado.");
    }

    const providedEmail = args.guestEmail.trim().toLowerCase();
    const expectedEmail = (order.guestEmail ?? "").trim().toLowerCase();
    if (!providedEmail || providedEmail !== expectedEmail) {
      throw new Error("Não foi possível validar o pedido.");
    }

    if (!order.paymentId || order.paymentId !== args.paymentId) {
      throw new Error("Pagamento inválido para este pedido.");
    }

    const payment = await ctx.db.get(args.paymentId);
    if (!payment || payment.ctId !== args.ctId) {
      throw new Error("Pagamento não encontrado.");
    }
    if (payment.status !== "pending") {
      throw new Error("Este pagamento já foi processado.");
    }
    if (payment.type !== "store") {
      throw new Error("Pagamento inválido.");
    }

    await ctx.db.patch(args.paymentId, {
      paymentMethod: "pix",
      paymentProofStorageId: args.paymentProofStorageId,
      notes: "Pix manual — comprovante anexado na compra pós-matrícula.",
      updatedAt: Date.now(),
    });

    return { success: true as const };
  },
});

async function restoreOrderStock(ctx: any, orderId: Id<"storeOrders">) {
  const items = await ctx.db
    .query("storeOrderItems")
    .withIndex("by_order", (q: any) => q.eq("orderId", orderId))
    .collect();

  for (const it of items) {
    const product = await ctx.db.get(it.productId);
    if (!product) continue;
    const current = Number(product.stockQty ?? 0);
    await ctx.db.patch(product._id, {
      stockQty: current + it.qty,
      updatedAt: Date.now(),
    });
  }
}

async function deleteStoreOrderPayment(ctx: any, paymentId: Id<"payments">) {
  const couponUses = await ctx.db
    .query("discountCouponUses")
    .withIndex("by_payment", (q: any) => q.eq("paymentId", paymentId))
    .collect();
  for (const use of couponUses) {
    await ctx.db.delete(use._id);
  }
  await ctx.db.delete(paymentId);
}

export const cancelAdminOrder = mutation({
  args: {
    token: v.string(),
    orderId: v.id("storeOrders"),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    await assertStoreEnabled(ctx, ctId);

    const order = await ctx.db.get(args.orderId);
    if (!order || order.ctId !== ctId) {
      throw new Error("Pedido não encontrado ou sem permissão.");
    }
    if (order.status === "paid") {
      throw new Error("Pedidos pagos não podem ser cancelados.");
    }
    if (order.status === "cancelled") {
      throw new Error("Este pedido já está cancelado.");
    }

    await restoreOrderStock(ctx, args.orderId);

    const now = Date.now();
    if (order.paymentId) {
      const payment = await ctx.db.get(order.paymentId);
      if (payment?.status === "pending") {
        await ctx.runMutation(internal.payments.markPaymentCancelled, {
          id: order.paymentId,
          cancelReason: "Pedido cancelado pelo administrador",
        });
      }
    }

    await ctx.db.patch(args.orderId, {
      status: "cancelled",
      updatedAt: now,
    });
  },
});

export const deleteAdminOrder = mutation({
  args: {
    token: v.string(),
    orderId: v.id("storeOrders"),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    await assertStoreEnabled(ctx, ctId);

    const order = await ctx.db.get(args.orderId);
    if (!order || order.ctId !== ctId) {
      throw new Error("Pedido não encontrado ou sem permissão.");
    }
    if (order.status === "paid") {
      throw new Error("Pedidos pagos não podem ser excluídos.");
    }
    if (order.status === "pending_payment") {
      throw new Error("Cancele o pedido antes de excluir.");
    }
    if (order.status !== "cancelled") {
      throw new Error("Somente pedidos cancelados podem ser excluídos.");
    }

    const items = await ctx.db
      .query("storeOrderItems")
      .withIndex("by_order", (q: any) => q.eq("orderId", args.orderId))
      .collect();
    for (const it of items) {
      await ctx.db.delete(it._id);
    }

    if (order.paymentId) {
      const payment = await ctx.db.get(order.paymentId);
      if (payment && payment.status !== "paid") {
        await deleteStoreOrderPayment(ctx, order.paymentId);
      }
    }

    await ctx.db.delete(args.orderId);
  },
});

export const internalMarkOrderPaid = internalMutation({
  args: {
    paymentId: v.id("payments"),
    paidAt: v.optional(v.string()),
    paidAmount: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    const payment = await ctx.db.get(args.paymentId);
    if (!payment) return;
    if (payment.type !== "store") return;

    const order = await ctx.db
      .query("storeOrders")
      .withIndex("by_payment", (q) => q.eq("paymentId", args.paymentId))
      .unique();
    if (!order) return;

    const paidAt = args.paidAt ?? payment.paidAt ?? new Date().toISOString();
    const paidAmount = args.paidAmount ?? payment.paidAmount ?? payment.expectedAmount;
    const paidAmountCents = Math.round(paidAmount * 100);

    await ctx.db.patch(order._id, {
      status: "paid",
      paidAt,
      paidAmountCents,
      updatedAt: Date.now(),
    });
  },
});
