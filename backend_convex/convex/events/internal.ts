import { v } from "convex/values";

import {
  internalMutation,
  internalQuery,
} from "../_generated/server";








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











export const sendEventReminders = internalMutation({
  args: {},
  handler: async (ctx) => {
    const now = Date.now();
    const tomorrowStart = new Date();
    tomorrowStart.setHours(0, 0, 0, 0);
    const start = tomorrowStart.getTime();
    const inTwoDays = start + 2 * 24 * 60 * 60 * 1000;

    const events = await ctx.db
      .query("events")
      .withIndex("by_visibility_status_starts")
      .filter((q) =>
        q.and(
          q.eq(q.field("status"), "published"),
          q.gte(q.field("startsAt"), now),
          q.lt(q.field("startsAt"), inTwoDays),
        ),
      )
      .collect();

    for (const event of events) {
      const hoursUntil = Math.round((event.startsAt - now) / (60 * 60 * 1000));
      const phase = hoursUntil <= 12 ? "today" : "tomorrow";
      const regs = await ctx.db
        .query("eventRegistrations")
        .withIndex("by_event_status", (q) => q.eq("eventId", event._id).eq("status", "confirmed"))
        .collect();

      for (const reg of regs) {
        if (!reg.studentId) continue;
        const student = await ctx.db.get(reg.studentId);
        if (!student?.userId) continue;
        const noteTag = `reminder:${phase}`;
        if (reg.notes?.includes(noteTag)) continue;
        await ctx.db.insert("notifications", {
          userId: student.userId,
          title: phase === "today" ? `Hoje é o dia: ${event.title}` : `Amanhã: ${event.title}`,
          message:
            phase === "today"
              ? `Não esqueça do evento hoje${event.location ? ` em ${event.location}` : ""}.`
              : `Seu evento começa amanhã às ${new Date(event.startsAt).toLocaleTimeString("pt-BR", { hour: "2-digit", minute: "2-digit" })}.`,
          type: "info",
          status: "unread",
          link: "/meus-eventos",
          createdAt: Date.now(),
        });
        await ctx.db.patch(reg._id, {
          notes: `${reg.notes ?? ""} ${noteTag}`.trim(),
          updatedAt: Date.now(),
        });
      }
    }
  },
});

export const internalGetEvent = internalQuery({
  args: { id: v.id("events") },
  handler: async (ctx, args) => ctx.db.get(args.id),
});

export const internalGetRegistration = internalQuery({
  args: { id: v.id("eventRegistrations") },
  handler: async (ctx, args) => ctx.db.get(args.id),
});

export const internalAttachPaymentToRegistration = internalMutation({
  args: {
    registrationId: v.id("eventRegistrations"),
    paymentId: v.id("payments"),
    discountCouponId: v.optional(v.id("discountCoupons")),
    amountChargedCents: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    const reg = await ctx.db.get(args.registrationId);
    if (!reg) throw new Error("Inscrição não encontrada.");
    await ctx.db.patch(reg._id, {
      paymentId: args.paymentId,
      discountCouponId: args.discountCouponId,
      amountPaid: args.amountChargedCents,
      updatedAt: Date.now(),
    });
  },
});

export const internalMarkRegistrationPaid = internalMutation({
  args: { registrationId: v.id("eventRegistrations") },
  handler: async (ctx, args) => {
    const reg = await ctx.db.get(args.registrationId);
    if (!reg) return;
    if (reg.status === "checked_in") return;
    const event = await ctx.db.get(reg.eventId);
    const requiresApproval = event?.requiresApproval ?? false;
    const now = Date.now();
    await ctx.db.patch(reg._id, {
      status: requiresApproval ? "pending" : "confirmed",
      confirmedAt: requiresApproval ? reg.confirmedAt : now,
      updatedAt: now,
    });
  },
});