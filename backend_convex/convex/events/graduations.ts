import { v } from "convex/values";

import {
  mutation,
  query,
  type QueryCtx,
  type MutationCtx,
} from "../_generated/server";

import {
  getAuthAdminCTId,
  assertEventsEnabled,
} from "../utils";


import type { Doc, Id } from "../_generated/dataModel";





export const eventTypeValidator = v.union(
  v.literal("graduation"),
  v.literal("tournament"),
  v.literal("seminar"),
);

export const eventStatusValidator = v.union(
  v.literal("draft"),
  v.literal("published"),
  v.literal("cancelled"),
  v.literal("completed"),
);

export const eventVisibilityValidator = v.union(v.literal("internal"), v.literal("public"));

export const registrationStatusValidator = v.union(
  v.literal("pending"),
  v.literal("confirmed"),
  v.literal("cancelled"),
  v.literal("waitlist"),
  v.literal("checked_in"),
);


const sponsorItemValidator = v.object({
  name: v.optional(v.string()),
  storageId: v.id("_storage"),
});


async function getAuthAdminCTIdWithEvents(
  ctx: QueryCtx | MutationCtx,
  token: string,
): Promise<Id<"cts">> {
  const ctId = await getAuthAdminCTId(ctx, token);
  await assertEventsEnabled(ctx, ctId);
  return ctId;
}


async function getOwnedEvent(
  ctx: QueryCtx | MutationCtx,
  ctId: Id<"cts">,
  id: Id<"events">,
): Promise<Doc<"events">> {
  const event = await ctx.db.get(id);
  if (!event || event.ctId !== ctId) {
    throw new Error("Evento não encontrado.");
  }
  return event;
}







export const listEligibleStudentsForGraduation = query({
  args: { token: v.string(), eventId: v.id("events") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const event = await getOwnedEvent(ctx, ctId, args.eventId);
    const students = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    return students
      .filter((s) => s.studentStatus !== "inactive")
      .filter((s) => {
        if (!event.categoryFilters || event.categoryFilters.length === 0) {
          return true;
        }
        return s.categoryId && event.categoryFilters.includes(s.categoryId);
      })
      .map((s) => ({
        _id: s._id,
        name: s.name,
        email: s.email,
        categoryId: s.categoryId,
      }))
      .sort((a, b) => a.name.localeCompare(b.name, "pt-BR"));
  },
});

export const listGraduationsByEvent = query({
  args: { token: v.string(), eventId: v.id("events") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const event = await getOwnedEvent(ctx, ctId, args.eventId);
    if (event.type !== "graduation") return [];
    const graduations = await ctx.db
      .query("eventGraduations")
      .withIndex("by_event", (q) => q.eq("eventId", event._id))
      .collect();
    return await Promise.all(
      graduations.map(async (g) => {
        const student = await ctx.db.get(g.studentId);
        const instructor = g.decidedBy ? await ctx.db.get(g.decidedBy) : null;
        return {
          ...g,
          student: student ? { _id: student._id, name: student.name } : null,
          instructor: instructor ? { _id: instructor._id, name: instructor.name } : null,
        };
      }),
    );
  },
});

export const addGraduation = mutation({
  args: {
    token: v.string(),
    eventId: v.id("events"),
    studentId: v.id("members"),
    toLevel: v.string(),
    fromLevel: v.optional(v.string()),
    decidedBy: v.optional(v.id("members")),
    notes: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const event = await getOwnedEvent(ctx, ctId, args.eventId);
    if (event.type !== "graduation") {
      throw new Error("Apenas eventos de graduação aceitam promoções.");
    }
    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== ctId) {
      throw new Error("Aluno não encontrado neste CT.");
    }

    const existing = await ctx.db
      .query("eventGraduations")
      .withIndex("by_event", (q) => q.eq("eventId", event._id))
      .collect();
    const already = existing.find((g) => g.studentId === args.studentId);
    if (already) {
      await ctx.db.patch(already._id, {
        toLevel: args.toLevel,
        fromLevel: args.fromLevel,
        decidedBy: args.decidedBy,
        notes: args.notes,
      });
      return already._id;
    }

    return await ctx.db.insert("eventGraduations", {
      ctId,
      eventId: event._id,
      studentId: args.studentId,
      fromLevel: args.fromLevel,
      toLevel: args.toLevel,
      decidedBy: args.decidedBy,
      notes: args.notes,
      createdAt: Date.now(),
    });
  },
});

export const removeGraduation = mutation({
  args: { token: v.string(), id: v.id("eventGraduations") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const grad = await ctx.db.get(args.id);
    if (!grad || grad.ctId !== ctId) throw new Error("Graduação não encontrada.");
    await ctx.db.delete(args.id);
  },
});