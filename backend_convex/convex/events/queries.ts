import { v } from "convex/values";

import {
  query,
  type QueryCtx,
  type MutationCtx,
} from "../_generated/server";

import {
  getUserId,
  getAuthAdminCTId,
  resolveCtByDomain,
  assertEventsEnabled,
  isEventsEnabled,
} from "../utils";


import type { Doc, Id } from "../_generated/dataModel";

import { isSponsorPubliclyVisible } from "../lib/sponsorVisibility";

import { resolveStorageRefUrl } from "../lib/storageUrl";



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

async function getStudentForUser(
  ctx: QueryCtx | MutationCtx,
  user: Doc<"users">,
): Promise<Doc<"members"> | null> {
  if (user.role !== "user") return null;
  const student = await ctx.db
    .query("members")
    .withIndex("by_userId", (q) => q.eq("userId", user._id))
    .unique();
  return student;
}

async function countConfirmedRegistrations(
  ctx: QueryCtx | MutationCtx,
  eventId: Id<"events">,
): Promise<number> {
  const confirmed = await ctx.db
    .query("eventRegistrations")
    .withIndex("by_event_status", (q) => q.eq("eventId", eventId).eq("status", "confirmed"))
    .collect();
  const checkedIn = await ctx.db
    .query("eventRegistrations")
    .withIndex("by_event_status", (q) => q.eq("eventId", eventId).eq("status", "checked_in"))
    .collect();
  return confirmed.length + checkedIn.length;
}



async function resolveSponsorsForEvent(
  ctx: QueryCtx,
  event: Doc<"events">,
  ct: Doc<"cts"> | null,
): Promise<Array<{ name?: string; url: string | null }>> {
  if (event.sponsorOverrides !== undefined) {
    if (!event.sponsorOverrides.length) return [];
    return Promise.all(
      event.sponsorOverrides.map(async (s) => ({
        name: s.name,
        url: await ctx.storage.getUrl(s.storageId),
      })),
    );
  }

  if (!ct) return [];

  const sponsors = await ctx.db
    .query("sponsors")
    .withIndex("by_ct", (q) => q.eq("ctId", ct._id))
    .collect();

  const visible = sponsors
    .filter((s) => s.showOnFightCard && isSponsorPubliclyVisible(s))
    .sort((a, b) => (a.order ?? 0) - (b.order ?? 0));

  if (visible.length > 0) {
    return Promise.all(
      visible.map(async (s) => ({
        name: s.name,
        url: await ctx.storage.getUrl(s.logoStorageId),
      })),
    );
  }

  const legacy = ct.defaultSponsors ?? [];
  if (!legacy.length) return [];
  return Promise.all(
    legacy.map(async (s) => ({
      name: s.name,
      url: await ctx.storage.getUrl(s.storageId),
    })),
  );
}


export const listByCT = query({
  args: {
    token: v.string(),
    status: v.optional(eventStatusValidator),
    type: v.optional(eventTypeValidator),
    limit: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const q = ctx.db
      .query("events")
      .withIndex("by_ct_starts_at", (b) => b.eq("ctId", ctId))
      .order("desc");
    const all = await q.collect();
    const filtered = all.filter((e) => {
      if (args.status && e.status !== args.status) return false;
      if (args.type && e.type !== args.type) return false;
      return true;
    });
    const limited = args.limit ? filtered.slice(0, args.limit) : filtered;
    return await Promise.all(
      limited.map(async (e) => ({
        ...e,
        coverUrl: e.coverStorageId ? await resolveStorageRefUrl(ctx, e.coverStorageId) : null,
      })),
    );
  },
});

export const getById = query({
  args: { token: v.string(), id: v.id("events") },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    const event = await ctx.db.get(args.id);
    if (!event) return null;
    if (!user.ctId || user.ctId !== event.ctId) {
      throw new Error("Acesso negado a este evento.");
    }
    await assertEventsEnabled(ctx, event.ctId);
    const coverUrl = event.coverStorageId ? await resolveStorageRefUrl(ctx, event.coverStorageId) : null;
    const ct = await ctx.db.get(event.ctId);
    const sponsors = await resolveSponsorsForEvent(ctx, event, ct);
    return { ...event, coverUrl, sponsors };
  },
});

export const getEventStats = query({
  args: { token: v.string(), eventId: v.id("events") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const event = await getOwnedEvent(ctx, ctId, args.eventId);
    const regs = await ctx.db
      .query("eventRegistrations")
      .withIndex("by_event", (q) => q.eq("eventId", event._id))
      .collect();
    const totalsByStatus = regs.reduce<Record<string, number>>((acc, r) => {
      acc[r.status] = (acc[r.status] ?? 0) + 1;
      return acc;
    }, {});
    const totalRevenueCents = regs.reduce((sum, r) => sum + (r.amountPaid ?? 0), 0);
    return {
      total: regs.length,
      byStatus: totalsByStatus,
      confirmed: (totalsByStatus.confirmed ?? 0) + (totalsByStatus.checked_in ?? 0),
      pending: totalsByStatus.pending ?? 0,
      cancelled: totalsByStatus.cancelled ?? 0,
      waitlist: totalsByStatus.waitlist ?? 0,
      checkedIn: totalsByStatus.checked_in ?? 0,
      totalRevenueCents,
      capacity: event.capacity ?? null,
    };
  },
});

export const listMyEvents = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    if (!user.ctId) return [];
    if (!(await isEventsEnabled(ctx, user.ctId))) return [];
    const student = await getStudentForUser(ctx, user);

    const events = await ctx.db
      .query("events")
      .withIndex("by_ct_status", (q) => q.eq("ctId", user.ctId!).eq("status", "published"))
      .collect();

    const completed = await ctx.db
      .query("events")
      .withIndex("by_ct_status", (q) => q.eq("ctId", user.ctId!).eq("status", "completed"))
      .collect();

    const all = [...events, ...completed];

    const myRegistrations = student
      ? await ctx.db
          .query("eventRegistrations")
          .withIndex("by_student", (q) => q.eq("studentId", student._id))
          .collect()
      : [];
    const myRegByEvent = new Map(myRegistrations.map((r) => [r.eventId, r]));

    return await Promise.all(
      all
        .sort((a, b) => a.startsAt - b.startsAt)
        .map(async (event) => {
          const reg = myRegByEvent.get(event._id) ?? null;
          const coverUrl = event.coverStorageId
            ? await resolveStorageRefUrl(ctx, event.coverStorageId)
            : null;
          return {
            ...event,
            coverUrl,
            myRegistration: reg,
          };
        }),
    );
  },
});

export const listPublicByCt = query({
  args: {
    subdomain: v.optional(v.string()),
    customDomain: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    let ct: Doc<"cts"> | null = null;
    if (args.customDomain) {
      ct = await resolveCtByDomain(ctx, args.customDomain, true);
    } else if (args.subdomain) {
      ct = await resolveCtByDomain(ctx, args.subdomain, false);
    }
    if (!ct) return [];
    if (!ct.eventsEnabled) return [];
    const events = await ctx.db
      .query("events")
      .withIndex("by_ct_status", (q) => q.eq("ctId", ct!._id).eq("status", "published"))
      .collect();
    const filtered = events
      .filter((e) => e.visibility === "public")
      .sort((a, b) => a.startsAt - b.startsAt);

    return await Promise.all(
      filtered.map(async (e) => {
        const coverUrl = e.coverStorageId ? await resolveStorageRefUrl(ctx, e.coverStorageId) : null;
        const confirmedCount = await countConfirmedRegistrations(ctx, e._id);
        const sponsors = await resolveSponsorsForEvent(ctx, e, ct);
        return {
          _id: e._id,
          slug: e.slug,
          title: e.title,
          description: e.description,
          type: e.type,
          startsAt: e.startsAt,
          endsAt: e.endsAt,
          location: e.location,
          coverStorageId: e.coverStorageId,
          coverUrl,
          priceCents: e.priceCents ?? 0,
          capacity: e.capacity ?? null,
          confirmedCount,
          registrationOpensAt: e.registrationOpensAt,
          registrationClosesAt: e.registrationClosesAt,
          requiresApproval: e.requiresApproval ?? false,
          allowCoupons: e.allowCoupons ?? false,
          sponsors,
        };
      }),
    );
  },
});

export const getPublicBySlug = query({
  args: {
    slug: v.string(),
    subdomain: v.optional(v.string()),
    customDomain: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    let ct: Doc<"cts"> | null = null;
    if (args.customDomain) {
      ct = await resolveCtByDomain(ctx, args.customDomain, true);
    } else if (args.subdomain) {
      ct = await resolveCtByDomain(ctx, args.subdomain, false);
    }
    if (!ct) return null;
    if (!ct.eventsEnabled) return null;
    const event = await ctx.db
      .query("events")
      .withIndex("by_ct_slug", (q) => q.eq("ctId", ct!._id).eq("slug", args.slug))
      .unique();
    if (!event) return null;
    if (event.visibility !== "public") return null;
    if (event.status !== "published" && event.status !== "completed") return null;

    const confirmedCount = await countConfirmedRegistrations(ctx, event._id);
    const coverUrl = event.coverStorageId ? await resolveStorageRefUrl(ctx, event.coverStorageId) : null;
    const sponsors = await resolveSponsorsForEvent(ctx, event, ct);

    return {
      ct: {
        _id: ct._id,
        name: ct.name,
        logoUrl: ct.logoUrl,
        subdomain: ct.subdomain,
        customDomain: ct.customDomain,
        primaryColor: ct.primaryColor,
        secondaryColor: ct.secondaryColor,
      },
      event: {
        _id: event._id,
        slug: event.slug,
        type: event.type,
        title: event.title,
        description: event.description,
        startsAt: event.startsAt,
        endsAt: event.endsAt,
        location: event.location,
        coverStorageId: event.coverStorageId,
        coverUrl,
        priceCents: event.priceCents ?? 0,
        allowCoupons: event.allowCoupons ?? false,
        capacity: event.capacity ?? null,
        confirmedCount,
        registrationOpensAt: event.registrationOpensAt,
        registrationClosesAt: event.registrationClosesAt,
        requiresApproval: event.requiresApproval ?? false,
        status: event.status,
        sponsors,
      },
    };
  },
});

export const getPublicFileUrl = query({
  args: { storageId: v.string() },
  handler: async (ctx, args) => {
    try {
      return await resolveStorageRefUrl(ctx, args.storageId);
    } catch {
      return null;
    }
  },
});