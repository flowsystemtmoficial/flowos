import { v } from "convex/values";
import { mutation, query } from "./_generated/server";
import type { Id } from "./_generated/dataModel";
import { assertAdminAccess } from "./utils";

const reportedByValidator = v.union(
  v.literal("professor"),
  v.literal("aluno"),
  v.literal("admin"),
  v.literal("sistema"),
);

const areaValidator = v.union(
  v.literal("cadastro"),
  v.literal("pix"),
  v.literal("pagamentos"),
  v.literal("dashboard"),
  v.literal("inadimplentes"),
  v.literal("cupom"),
  v.literal("qr_code"),
  v.literal("eventos"),
  v.literal("loja"),
  v.literal("patrocinadores"),
  v.literal("onboarding"),
  v.literal("autenticacao"),
  v.literal("outro"),
);

const priorityValidator = v.union(
  v.literal("P0"),
  v.literal("P1"),
  v.literal("P2"),
  v.literal("P3"),
);

const statusValidator = v.union(
  v.literal("aberto"),
  v.literal("investigando"),
  v.literal("corrigindo"),
  v.literal("aguardando_teste"),
  v.literal("resolvido"),
  v.literal("descartado"),
);

export const listByCt = query({
  args: {
    adminPassword: v.string(),
    ctId: v.id("cts"),
    status: v.optional(statusValidator),
    priority: v.optional(priorityValidator),
    area: v.optional(areaValidator),
    limit: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);

    const limit = Math.min(Math.max(args.limit ?? 200, 1), 500);

    let q = ctx.db
      .query("pilotIssues")
      .withIndex("by_ct_created", (qq) => qq.eq("ctId", args.ctId))
      .order("desc");

    // Convex indexes não suportam filtros adicionais fora das chaves.
    // Como o volume por CT deve ser baixo no piloto, filtramos em memória.
    const items = (await q.take(limit)).filter((it) => {
      if (args.status && it.status !== args.status) return false;
      if (args.priority && it.priority !== args.priority) return false;
      if (args.area && it.area !== args.area) return false;
      return true;
    });

    return items;
  },
});

export const getStatsByCt = query({
  args: { adminPassword: v.string(), ctId: v.id("cts") },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);

    const items = await ctx.db
      .query("pilotIssues")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .collect();

    const open = items.filter((i) => i.status !== "resolvido" && i.status !== "descartado");

    const countByPriority = new Map<string, number>();
    for (const it of open) {
      countByPriority.set(it.priority, (countByPriority.get(it.priority) ?? 0) + 1);
    }

    const resolved = items.filter((i) => i.status === "resolvido").length;

    return {
      openTotal: open.length,
      openP0: countByPriority.get("P0") ?? 0,
      openP1: countByPriority.get("P1") ?? 0,
      resolvedTotal: resolved,
    };
  },
});

export const getStatsByCts = query({
  args: { adminPassword: v.string(), ctIds: v.array(v.id("cts")) },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);

    const ctIds = [...new Set(args.ctIds)];
    const results = await Promise.all(
      ctIds.map(async (ctId) => {
        const items = await ctx.db
          .query("pilotIssues")
          .withIndex("by_ct", (q) => q.eq("ctId", ctId))
          .collect();

        const open = items.filter((i) => i.status !== "resolvido" && i.status !== "descartado");
        const openP0 = open.filter((i) => i.priority === "P0").length;
        const openP1 = open.filter((i) => i.priority === "P1").length;
        const resolvedTotal = items.filter((i) => i.status === "resolvido").length;

        return [
          ctId,
          {
            openTotal: open.length,
            openP0,
            openP1,
            resolvedTotal,
          },
        ] as const;
      }),
    );

    return Object.fromEntries(results);
  },
});

export const create = mutation({
  args: {
    adminPassword: v.string(),
    ctId: v.id("cts"),
    leadId: v.optional(v.id("crmLeads")),
    pilotId: v.optional(v.id("validationPilots")),
    title: v.string(),
    description: v.string(),
    reportedBy: reportedByValidator,
    area: areaValidator,
    priority: priorityValidator,
    reproductionSteps: v.optional(v.string()),
    expectedBehavior: v.optional(v.string()),
    actualBehavior: v.optional(v.string()),
    evidenceUrl: v.optional(v.string()),
    workaround: v.optional(v.string()),
    relatedFiles: v.optional(v.array(v.string())),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const now = Date.now();

    const { adminPassword, ...data } = args;
    return await ctx.db.insert("pilotIssues", {
      ...data,
      status: "aberto",
      createdAt: now,
      updatedAt: now,
    });
  },
});

export const update = mutation({
  args: {
    adminPassword: v.string(),
    id: v.id("pilotIssues"),
    title: v.optional(v.string()),
    description: v.optional(v.string()),
    reportedBy: v.optional(reportedByValidator),
    area: v.optional(areaValidator),
    priority: v.optional(priorityValidator),
    status: v.optional(statusValidator),
    reproductionSteps: v.optional(v.string()),
    expectedBehavior: v.optional(v.string()),
    actualBehavior: v.optional(v.string()),
    evidenceUrl: v.optional(v.string()),
    workaround: v.optional(v.string()),
    relatedFiles: v.optional(v.array(v.string())),
    testedBy: v.optional(v.string()),
    resolutionNotes: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);

    const { adminPassword, id, ...updates } = args;
    const existing = await ctx.db.get(id);
    if (!existing) throw new Error("Issue não encontrada");

    const next: Record<string, unknown> = { ...updates, updatedAt: Date.now() };

    if (updates.status === "resolvido" && existing.status !== "resolvido") {
      next.resolvedAt = Date.now();
    }
    if (updates.status && updates.status !== "resolvido") {
      next.resolvedAt = undefined;
    }

    await ctx.db.patch(id, next as any);
  },
});

export const markResolved = mutation({
  args: {
    adminPassword: v.string(),
    id: v.id("pilotIssues"),
    testedBy: v.optional(v.string()),
    resolutionNotes: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const now = Date.now();

    const existing = await ctx.db.get(args.id);
    if (!existing) throw new Error("Issue não encontrada");

    await ctx.db.patch(args.id, {
      status: "resolvido",
      testedBy: args.testedBy?.trim() || undefined,
      resolutionNotes: args.resolutionNotes?.trim() || undefined,
      resolvedAt: now,
      updatedAt: now,
    });
  },
});

export function isCriticalIssue(i: {
  priority: "P0" | "P1" | "P2" | "P3";
  status:
    | "aberto"
    | "investigando"
    | "corrigindo"
    | "aguardando_teste"
    | "resolvido"
    | "descartado";
}) {
  const isOpen = i.status !== "resolvido" && i.status !== "descartado";
  return isOpen && (i.priority === "P0" || i.priority === "P1");
}
