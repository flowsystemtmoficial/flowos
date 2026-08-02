import { v } from "convex/values";
import { mutation, query } from "./_generated/server";

async function assertSession(ctx: any, token: string) {
  const session = await ctx.db
    .query("sessions")
    .withIndex("by_token", (q: any) => q.eq("token", token))
    .unique();
  if (!session || session.expiresAt < Date.now()) throw new Error("Unauthorized");
  return session;
}

export const list = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    return await ctx.db.query("gt_plans").order("desc").collect();
  },
});

export const create = mutation({
  args: {
    token: v.string(),
    name: v.string(),
    price: v.number(),
    setupFee: v.optional(v.number()),
    type: v.string(),
    features: v.array(v.string()),
    popular: v.optional(v.boolean()),
    active: v.boolean(),
  },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    const { token, ...data } = args;
    return await ctx.db.insert("gt_plans", {
      ...data,
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });
  },
});

export const update = mutation({
  args: {
    token: v.string(),
    id: v.id("gt_plans"),
    name: v.optional(v.string()),
    price: v.optional(v.number()),
    setupFee: v.optional(v.number()),
    type: v.optional(v.string()),
    features: v.optional(v.array(v.string())),
    popular: v.optional(v.boolean()),
    active: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    const { token, id, ...updates } = args;
    await ctx.db.patch(id, { ...updates, updatedAt: Date.now() });
  },
});

export const remove = mutation({
  args: { token: v.string(), id: v.id("gt_plans") },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    await ctx.db.delete(args.id);
  },
});

export const seedDefaults = mutation({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    
    // Check if plans already exist
    const existing = await ctx.db.query("gt_plans").collect();
    if (existing.length > 0) return { count: 0, message: "Plans already seeded" };

    const defaults = [
      {
        name: "Guardian Bronze",
        price: 49.90,
        setupFee: 50.00,
        type: "basic",
        features: [
          "Localização em Tempo Real",
          "Histórico de 7 Dias",
          "Alertas de Ignição",
          "Suporte em Horário Comercial",
        ],
        popular: false,
        active: true,
      },
      {
        name: "Guardian Silver",
        price: 89.90,
        setupFee: 80.00,
        type: "standard",
        features: [
          "Localização em Tempo Real J16 4G",
          "Histórico de 30 Dias",
          "Bloqueio de Motor via TCP",
          "Cercas Virtuais (Geofence)",
          "Alertas via Telegram/WhatsApp",
          "Suporte 24h",
        ],
        popular: true,
        active: true,
      },
      {
        name: "Guardian Gold",
        price: 129.90,
        setupFee: 100.00,
        type: "premium",
        features: [
          "Tudo do Plano Silver",
          "Histórico Ilimitado de Posições",
          "API de Integração Própria",
          "Assistência Técnica Inclusa",
          "Gestão de Manutenção Preventiva",
          "Gerente de Conta Exclusivo",
        ],
        popular: false,
        active: true,
      },
    ];

    let count = 0;
    for (const item of defaults) {
      await ctx.db.insert("gt_plans", {
        ...item,
        createdAt: Date.now(),
        updatedAt: Date.now(),
      });
      count++;
    }

    return { count, message: "Default plans seeded successfully" };
  },
});
