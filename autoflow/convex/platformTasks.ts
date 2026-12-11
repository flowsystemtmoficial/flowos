import { v } from "convex/values";
import {
  mutation,
  query,
  internalAction,
  internalQuery,
} from "./_generated/server";
import { paginationOptsValidator } from "convex/server";
import { internal } from "./_generated/api";
import { assertAdminAccess } from "./utils";
import type { Id } from "./_generated/dataModel";
import type { MutationCtx } from "./_generated/server";

const MAX_EXPORT = 5000;

const taskStatus = v.union(
  v.literal("todo"),
  v.literal("in_progress"),
  v.literal("done"),
  v.literal("cancelled"),
);

const taskPriority = v.union(
  v.literal("low"),
  v.literal("medium"),
  v.literal("high"),
  v.literal("urgent"),
);

const assigneeFilter = v.optional(
  v.union(v.id("users"), v.literal("unassigned")),
);

function str(vv: unknown): string {
  if (vv === undefined || vv === null) return "";
  return String(vv);
}

async function logRevision(
  ctx: MutationCtx,
  taskId: Id<"platformTasks">,
  field: string,
  oldValue: string,
  newValue: string,
) {
  if (oldValue === newValue) return;
  await ctx.db.insert("platformTaskRevisions", {
    taskId,
    field,
    oldValue,
    newValue,
    actor: "super_admin",
    createdAt: Date.now(),
  });
}

function taskListFilter(
  args: {
    status?: "todo" | "in_progress" | "done" | "cancelled";
    priority?: "low" | "medium" | "high" | "urgent";
    assigneeFilter?: Id<"users"> | "unassigned";
    createdFrom?: number;
    createdTo?: number;
    dueFrom?: number;
    dueTo?: number;
  },
  opts: { skipSearchIndexedFields?: boolean },
) {
  return (q: any) => {
    const parts: any[] = [];
    const skip = opts.skipSearchIndexedFields ?? false;
    if (!skip) {
      if (args.status !== undefined) parts.push(q.eq(q.field("status"), args.status));
      if (args.priority !== undefined) {
        parts.push(q.eq(q.field("priority"), args.priority));
      }
      if (args.assigneeFilter === "unassigned") {
        parts.push(q.eq(q.field("assigneeId"), undefined));
      } else if (args.assigneeFilter) {
        parts.push(q.eq(q.field("assigneeId"), args.assigneeFilter));
      }
    } else {
      if (args.assigneeFilter === "unassigned") {
        parts.push(q.eq(q.field("assigneeId"), undefined));
      }
    }
    if (args.createdFrom !== undefined) {
      parts.push(q.gte(q.field("createdAt"), args.createdFrom));
    }
    if (args.createdTo !== undefined) {
      parts.push(q.lte(q.field("createdAt"), args.createdTo));
    }
    if (args.dueFrom !== undefined) {
      parts.push(q.gte(q.field("dueAt"), args.dueFrom));
    }
    if (args.dueTo !== undefined) {
      parts.push(q.lte(q.field("dueAt"), args.dueTo));
    }
    if (parts.length === 0) return true;
    return parts.reduce((a, b) => q.and(a, b));
  };
}

export const listPaginated = query({
  args: {
    adminPassword: v.string(),
    paginationOpts: paginationOptsValidator,
    search: v.optional(v.string()),
    status: v.optional(taskStatus),
    priority: v.optional(taskPriority),
    assigneeFilter,
    createdFrom: v.optional(v.number()),
    createdTo: v.optional(v.number()),
    dueFrom: v.optional(v.number()),
    dueTo: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const search = args.search?.trim() ?? "";
    const filterArgs = {
      status: args.status,
      priority: args.priority,
      assigneeFilter: args.assigneeFilter,
      createdFrom: args.createdFrom,
      createdTo: args.createdTo,
      dueFrom: args.dueFrom,
      dueTo: args.dueTo,
    };

    if (search.length > 0) {
      let chain = ctx.db
        .query("platformTasks")
        .withSearchIndex("search_tasks", (s) => {
          let b = s.search("title", search);
          if (args.status !== undefined) b = b.eq("status", args.status);
          if (args.priority !== undefined) b = b.eq("priority", args.priority);
          if (
            args.assigneeFilter &&
            args.assigneeFilter !== "unassigned"
          ) {
            b = b.eq("assigneeId", args.assigneeFilter);
          }
          return b;
        });
      chain = chain.filter(taskListFilter(filterArgs, { skipSearchIndexedFields: true }));
      return await chain.paginate(args.paginationOpts);
    }

    const base = ctx.db
      .query("platformTasks")
      .withIndex("by_created_at")
      .order("desc")
      .filter(taskListFilter(filterArgs, { skipSearchIndexedFields: false }));
    return await base.paginate(args.paginationOpts);
  },
});

export const listForExport = query({
  args: {
    adminPassword: v.string(),
    search: v.optional(v.string()),
    status: v.optional(taskStatus),
    priority: v.optional(taskPriority),
    assigneeFilter,
    createdFrom: v.optional(v.number()),
    createdTo: v.optional(v.number()),
    dueFrom: v.optional(v.number()),
    dueTo: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const search = args.search?.trim() ?? "";
    const filterArgs = {
      status: args.status,
      priority: args.priority,
      assigneeFilter: args.assigneeFilter,
      createdFrom: args.createdFrom,
      createdTo: args.createdTo,
      dueFrom: args.dueFrom,
      dueTo: args.dueTo,
    };

    if (search.length > 0) {
      let chain = ctx.db
        .query("platformTasks")
        .withSearchIndex("search_tasks", (s) => {
          let b = s.search("title", search);
          if (args.status !== undefined) b = b.eq("status", args.status);
          if (args.priority !== undefined) b = b.eq("priority", args.priority);
          if (
            args.assigneeFilter &&
            args.assigneeFilter !== "unassigned"
          ) {
            b = b.eq("assigneeId", args.assigneeFilter);
          }
          return b;
        });
      chain = chain.filter(taskListFilter(filterArgs, { skipSearchIndexedFields: true }));
      return await chain.take(MAX_EXPORT);
    }

    return await ctx.db
      .query("platformTasks")
      .withIndex("by_created_at")
      .order("desc")
      .filter(taskListFilter(filterArgs, { skipSearchIndexedFields: false }))
      .take(MAX_EXPORT);
  },
});

export const getById = query({
  args: {
    adminPassword: v.string(),
    taskId: v.id("platformTasks"),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const task = await ctx.db.get(args.taskId);
    if (!task) return null;
    const assignee = task.assigneeId
      ? await ctx.db.get(task.assigneeId)
      : null;
    return {
      ...task,
      assignee: assignee
        ? { _id: assignee._id, name: assignee.name, email: assignee.email }
        : null,
    };
  },
});

export const listRevisions = query({
  args: {
    adminPassword: v.string(),
    taskId: v.id("platformTasks"),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    return await ctx.db
      .query("platformTaskRevisions")
      .withIndex("by_task_created", (q) => q.eq("taskId", args.taskId))
      .order("desc")
      .take(200);
  },
});

export const getAttachmentUrl = query({
  args: {
    adminPassword: v.string(),
    storageId: v.id("_storage"),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    return await ctx.storage.getUrl(args.storageId);
  },
});

export const generateAttachmentUploadUrl = mutation({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    return await ctx.storage.generateUploadUrl();
  },
});

export const create = mutation({
  args: {
    adminPassword: v.string(),
    title: v.string(),
    description: v.optional(v.string()),
    priority: taskPriority,
    status: taskStatus,
    assigneeId: v.optional(v.id("users")),
    dueAt: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const title = args.title.trim();
    if (!title) throw new Error("O título é obrigatório.");
    const now = Date.now();
    const id = await ctx.db.insert("platformTasks", {
      title,
      description: args.description?.trim() || undefined,
      priority: args.priority,
      status: args.status,
      assigneeId: args.assigneeId,
      dueAt: args.dueAt,
      createdAt: now,
      updatedAt: now,
    });

    await ctx.db.insert("auditLogs", {
      action: "platform_task_created",
      details: `Tarefa criada: ${title}`,
      createdAt: now,
    });

    if (args.assigneeId) {
      await ctx.scheduler.runAfter(0, internal.platformTasks.notifyAssigneeAction, {
        taskId: id,
        assigneeId: args.assigneeId,
        kind: "assigned",
        taskTitle: title,
      });
    }

    return id;
  },
});

export const update = mutation({
  args: {
    adminPassword: v.string(),
    taskId: v.id("platformTasks"),
    title: v.optional(v.string()),
    description: v.optional(v.string()),
    priority: v.optional(taskPriority),
    status: v.optional(taskStatus),
    assigneeId: v.optional(v.union(v.id("users"), v.null())),
    dueAt: v.optional(v.union(v.number(), v.null())),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const old = await ctx.db.get(args.taskId);
    if (!old) throw new Error("Tarefa não encontrada.");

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
    if (args.status !== undefined) patch.status = args.status;
    if (args.assigneeId !== undefined) {
      patch.assigneeId = args.assigneeId === null ? undefined : args.assigneeId;
    }
    if (args.dueAt !== undefined) {
      patch.dueAt = args.dueAt === null ? undefined : args.dueAt;
    }

    await logRevision(ctx, args.taskId, "title", str(old.title), str(patch.title ?? old.title));
    await logRevision(
      ctx,
      args.taskId,
      "description",
      str(old.description),
      str(patch.description !== undefined ? patch.description : old.description),
    );
    await logRevision(
      ctx,
      args.taskId,
      "priority",
      str(old.priority),
      str(patch.priority ?? old.priority),
    );
    await logRevision(
      ctx,
      args.taskId,
      "status",
      str(old.status),
      str(patch.status ?? old.status),
    );
    await logRevision(
      ctx,
      args.taskId,
      "assigneeId",
      str(old.assigneeId),
      str(
        patch.assigneeId !== undefined
          ? patch.assigneeId
          : old.assigneeId,
      ),
    );
    await logRevision(
      ctx,
      args.taskId,
      "dueAt",
      str(old.dueAt),
      str(patch.dueAt !== undefined ? patch.dueAt : old.dueAt),
    );

    await ctx.db.patch(args.taskId, patch as any);

    const newAssignee =
      patch.assigneeId !== undefined ? patch.assigneeId : old.assigneeId;
    const oldAssignee = old.assigneeId;
    const finalTitle = (patch.title as string) ?? old.title;

    if (
      newAssignee &&
      String(newAssignee) !== String(oldAssignee ?? "")
    ) {
      await ctx.scheduler.runAfter(0, internal.platformTasks.notifyAssigneeAction, {
        taskId: args.taskId,
        assigneeId: newAssignee as Id<"users">,
        kind: oldAssignee ? "updated" : "assigned",
        taskTitle: finalTitle,
      });
    }

    await ctx.db.insert("auditLogs", {
      action: "platform_task_updated",
      details: `Tarefa atualizada: ${finalTitle}`,
      createdAt: Date.now(),
    });

    return args.taskId;
  },
});

export const remove = mutation({
  args: {
    adminPassword: v.string(),
    taskId: v.id("platformTasks"),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const task = await ctx.db.get(args.taskId);
    if (!task) throw new Error("Tarefa não encontrada.");

    for (const sid of task.attachmentIds ?? []) {
      await ctx.storage.delete(sid);
    }

    const revs = await ctx.db
      .query("platformTaskRevisions")
      .withIndex("by_task", (q) => q.eq("taskId", args.taskId))
      .collect();
    for (const r of revs) {
      await ctx.db.delete(r._id);
    }

    await ctx.db.delete(args.taskId);
    await ctx.db.insert("auditLogs", {
      action: "platform_task_deleted",
      details: `Tarefa excluída: ${task.title}`,
      createdAt: Date.now(),
    });
  },
});

export const addAttachment = mutation({
  args: {
    adminPassword: v.string(),
    taskId: v.id("platformTasks"),
    storageId: v.id("_storage"),
    fileName: v.string(),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const task = await ctx.db.get(args.taskId);
    if (!task) throw new Error("Tarefa não encontrada.");
    const ids = [...(task.attachmentIds ?? [])];
    const names = [...(task.attachmentNames ?? [])];
    ids.push(args.storageId);
    names.push(args.fileName);
    await ctx.db.patch(args.taskId, {
      attachmentIds: ids,
      attachmentNames: names,
      updatedAt: Date.now(),
    });
  },
});

export const removeAttachment = mutation({
  args: {
    adminPassword: v.string(),
    taskId: v.id("platformTasks"),
    index: v.number(),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const task = await ctx.db.get(args.taskId);
    if (!task) throw new Error("Tarefa não encontrada.");
    const ids = [...(task.attachmentIds ?? [])];
    const names = [...(task.attachmentNames ?? [])];
    if (args.index < 0 || args.index >= ids.length) {
      throw new Error("Anexo inválido.");
    }
    const sid = ids[args.index];
    ids.splice(args.index, 1);
    names.splice(args.index, 1);
    await ctx.storage.delete(sid);
    await ctx.db.patch(args.taskId, {
      attachmentIds: ids.length ? ids : undefined,
      attachmentNames: names.length ? names : undefined,
      updatedAt: Date.now(),
    });
  },
});

export const getAssigneeForNotify = internalQuery({
  args: { userId: v.id("users") },
  handler: async (ctx, args) => {
    const u = await ctx.db.get(args.userId);
    if (!u) return null;
    return { email: u.email, name: u.name };
  },
});

export const notifyAssigneeAction = internalAction({
  args: {
    taskId: v.id("platformTasks"),
    assigneeId: v.id("users"),
    kind: v.union(v.literal("assigned"), v.literal("updated")),
    taskTitle: v.string(),
  },
  handler: async (ctx, args) => {
    const user = await ctx.runQuery(internal.platformTasks.getAssigneeForNotify, {
      userId: args.assigneeId,
    });
    if (!user) return;

    const subject =
      args.kind === "assigned"
        ? `[FightFlow] Nova tarefa atribuída: ${args.taskTitle}`
        : `[FightFlow] Tarefa atualizada: ${args.taskTitle}`;

    const body =
      args.kind === "assigned"
        ? `<p>Olá, ${user.name}.</p><p>Uma nova tarefa da plataforma foi atribuída a você: <strong>${args.taskTitle}</strong>.</p><p>Acesse o sistema para mais detalhes.</p>`
        : `<p>Olá, ${user.name}.</p><p>A tarefa <strong>${args.taskTitle}</strong> foi atualizada e continua sob sua responsabilidade.</p>`;

    await ctx.runAction(internal.emails.sendEmail, {
      to: user.email,
      subject,
      html: body,
      text: body.replace(/<[^>]+>/g, ""),
      identifier: "platform_task_notify",
      tags: [{ name: "kind", value: args.kind }],
    });
  },
});
