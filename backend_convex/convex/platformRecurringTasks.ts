import { v } from "convex/values";
import { mutation, query, internalMutation } from "./_generated/server";
import { internal } from "./_generated/api";
import { assertAdminAccess } from "./utils";
import type { MutationCtx } from "./_generated/server";
import type { Doc } from "./_generated/dataModel";

const taskPriority = v.union(
  v.literal("low"),
  v.literal("medium"),
  v.literal("high"),
  v.literal("urgent"),
);

function utcDayKey(ms: number): string {
  const d = new Date(ms);
  const y = d.getUTCFullYear();
  const m = String(d.getUTCMonth() + 1).padStart(2, "0");
  const day = String(d.getUTCDate()).padStart(2, "0");
  return `${y}-${m}-${day}`;
}

function endOfUtcDay(ms: number): number {
  const d = new Date(ms);
  return Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate(), 23, 59, 59, 999);
}

/** Interpreta YYYY-MM-DD como dia civil em UTC (alinhado ao cron e lastSpawnedDay). */
function parseUtcDayStart(ymd: string): number {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(ymd.trim());
  if (!m) throw new Error("Data inicial inválida. Use AAAA-MM-DD.");
  const y = Number(m[1]);
  const mo = Number(m[2]) - 1;
  const d = Number(m[3]);
  return Date.UTC(y, mo, d, 0, 0, 0, 0);
}

function parseUtcDayEnd(ymd: string): number {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(ymd.trim());
  if (!m) throw new Error("Data final inválida. Use AAAA-MM-DD.");
  const y = Number(m[1]);
  const mo = Number(m[2]) - 1;
  const d = Number(m[3]);
  return Date.UTC(y, mo, d, 23, 59, 59, 999);
}

async function trySpawnForRecurring(
  ctx: MutationCtx,
  r: Doc<"platformRecurringTasks">,
): Promise<boolean> {
  const now = Date.now();
  const todayKey = utcDayKey(now);
  if (!r.active) return false;
  if (r.lastSpawnedDay === todayKey) return false;
  if (utcDayKey(r.startsAt) > todayKey) return false;
  if (r.endsAt !== undefined && todayKey > utcDayKey(r.endsAt)) return false;

  const dueAt = endOfUtcDay(now);
  const taskId = await ctx.db.insert("platformTasks", {
    title: r.title,
    description: r.description,
    priority: r.priority,
    status: "todo",
    assigneeId: r.assigneeId,
    dueAt,
    recurringSourceId: r._id,
    createdAt: now,
    updatedAt: now,
  });

  await ctx.db.patch(r._id, {
    lastSpawnedDay: todayKey,
    updatedAt: now,
  });

  await ctx.db.insert("auditLogs", {
    action: "platform_recurring_spawned",
    details: `Hábito diário gerou tarefa: ${r.title} (${todayKey})`,
    createdAt: now,
  });

  if (r.notifyOnSpawn && r.assigneeId) {
    await ctx.scheduler.runAfter(0, internal.platformTasks.notifyAssigneeAction, {
      taskId,
      assigneeId: r.assigneeId,
      kind: "assigned",
      taskTitle: r.title,
    });
  }

  return true;
}

export const list = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    return await ctx.db
      .query("platformRecurringTasks")
      .withIndex("by_created_at")
      .order("desc")
      .collect();
  },
});

export const create = mutation({
  args: {
    adminPassword: v.string(),
    title: v.string(),
    description: v.optional(v.string()),
    priority: taskPriority,
    assigneeId: v.optional(v.id("users")),
    /** Primeiro dia em que o hábito pode gerar tarefas (AAAA-MM-DD, UTC). */
    startDate: v.string(),
    endDate: v.optional(v.string()),
    notifyOnSpawn: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const title = args.title.trim();
    if (!title) throw new Error("O título é obrigatório.");
    const now = Date.now();
    const startsAt = parseUtcDayStart(args.startDate);
    let endsAt: number | undefined;
    if (args.endDate !== undefined && args.endDate.trim() !== "") {
      endsAt = parseUtcDayEnd(args.endDate);
      if (endsAt < startsAt) {
        throw new Error("A data final deve ser igual ou posterior à data inicial.");
      }
    }

    const id = await ctx.db.insert("platformRecurringTasks", {
      title,
      description: args.description?.trim() || undefined,
      priority: args.priority,
      frequency: "daily",
      assigneeId: args.assigneeId,
      active: true,
      startsAt,
      endsAt,
      notifyOnSpawn: args.notifyOnSpawn ?? false,
      createdAt: now,
      updatedAt: now,
    });

    await ctx.db.insert("auditLogs", {
      action: "platform_recurring_created",
      details: `Hábito recorrente criado: ${title}`,
      createdAt: now,
    });

    const created = await ctx.db.get(id);
    if (created) await trySpawnForRecurring(ctx, created);

    return id;
  },
});

export const update = mutation({
  args: {
    adminPassword: v.string(),
    recurringId: v.id("platformRecurringTasks"),
    title: v.optional(v.string()),
    description: v.optional(v.string()),
    priority: v.optional(taskPriority),
    assigneeId: v.optional(v.union(v.id("users"), v.null())),
    startDate: v.optional(v.string()),
    endDate: v.optional(v.union(v.string(), v.null())),
    active: v.optional(v.boolean()),
    notifyOnSpawn: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const row = await ctx.db.get(args.recurringId);
    if (!row) throw new Error("Recorrência não encontrada.");

    const patch: Record<string, unknown> = { updatedAt: Date.now() };
    if (args.title !== undefined) {
      const t = args.title.trim();
      if (!t) throw new Error("O título não pode ser vazio.");
      patch.title = t;
    }
    if (args.description !== undefined) {
      patch.description = args.description.trim() || undefined;
    }
    if (args.priority !== undefined) patch.priority = args.priority;
    if (args.assigneeId !== undefined) {
      patch.assigneeId = args.assigneeId === null ? undefined : args.assigneeId;
    }
    if (args.startDate !== undefined) {
      patch.startsAt = parseUtcDayStart(args.startDate);
    }
    if (args.endDate !== undefined) {
      const ed = args.endDate;
      patch.endsAt = ed === null || ed === "" ? undefined : parseUtcDayEnd(ed);
    }
    if (args.active !== undefined) patch.active = args.active;
    if (args.notifyOnSpawn !== undefined) patch.notifyOnSpawn = args.notifyOnSpawn;

    const mergedStart = args.startDate !== undefined ? (patch.startsAt as number) : row.startsAt;
    const mergedEnd =
      args.endDate !== undefined ? (patch.endsAt as number | undefined) : row.endsAt;
    if (mergedEnd !== undefined && mergedEnd < mergedStart) {
      throw new Error("A data final deve ser igual ou posterior à data inicial.");
    }

    await ctx.db.patch(args.recurringId, patch as any);

    await ctx.db.insert("auditLogs", {
      action: "platform_recurring_updated",
      details: `Hábito atualizado: ${(patch.title as string) ?? row.title}`,
      createdAt: Date.now(),
    });

    const updated = await ctx.db.get(args.recurringId);
    if (updated?.active) await trySpawnForRecurring(ctx, updated);

    return args.recurringId;
  },
});

export const remove = mutation({
  args: {
    adminPassword: v.string(),
    recurringId: v.id("platformRecurringTasks"),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const row = await ctx.db.get(args.recurringId);
    if (!row) throw new Error("Recorrência não encontrada.");
    await ctx.db.delete(args.recurringId);
    await ctx.db.insert("auditLogs", {
      action: "platform_recurring_deleted",
      details: `Hábito removido: ${row.title}`,
      createdAt: Date.now(),
    });
  },
});

/** Chamado pelo cron diário: gera tarefas do dia para todos os hábitos ativos. */
export const spawnDailyRecurringTasks = internalMutation({
  args: {},
  handler: async (ctx) => {
    const rows = await ctx.db
      .query("platformRecurringTasks")
      .withIndex("by_active", (q) => q.eq("active", true))
      .collect();
    for (const r of rows) {
      const fresh = await ctx.db.get(r._id);
      if (fresh) await trySpawnForRecurring(ctx, fresh);
    }
  },
});

/** Permite testar geração imediata (uso interno / suporte). */
export const spawnForOne = internalMutation({
  args: { recurringId: v.id("platformRecurringTasks") },
  handler: async (ctx, args) => {
    const r = await ctx.db.get(args.recurringId);
    if (r) await trySpawnForRecurring(ctx, r);
  },
});
