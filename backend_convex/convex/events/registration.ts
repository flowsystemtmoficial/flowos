import { v } from "convex/values";

import {
  mutation,
  query,
  type QueryCtx,
  type MutationCtx,
} from "../_generated/server";

import {
  getUserId,
  getAuthAdminCTId,
  resolveCtByDomain,
  assertEventsEnabled,
} from "../utils";

import { generateSecureToken } from "../cryptoUtils";

import type { Doc, Id } from "../_generated/dataModel";


import { resolveStorageRefUrl } from "../lib/storageUrl";

type RegisterInternalResult =
  | { registrationId: Id<"eventRegistrations">; status: "confirmed" | "pending" | "waitlist" }
  | { needsPayment: true; registrationId: Id<"eventRegistrations">; priceCents: number };

type RegisterPublicResult =
  | {
      registrationId: Id<"eventRegistrations">;
      status: "confirmed" | "pending" | "waitlist";
      eventSlug: string;
    }
  | {
      /** Continua sinalizando que precisa de checkout Pix (gerado em seguida pelo cliente). */
      needsPayment: true;
      registrationId: Id<"eventRegistrations">;
      priceCents: number;
      eventSlug: string;
    }
  | {
      /**
       * Pagamento em dinheiro: já criamos `payments` com
       * `paymentMethod="cash"` e `cashApprovalStatus="pending"`. Inscrição
       * fica `pending` até o admin confirmar o recebimento no painel.
       */
      cashPending: true;
      registrationId: Id<"eventRegistrations">;
      priceCents: number;
      eventSlug: string;
    };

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

function isRegistrationOpen(event: Doc<"events">, now: number): boolean {
  if (event.status !== "published") return false;
  if (event.registrationOpensAt && now < event.registrationOpensAt) return false;
  if (event.registrationClosesAt && now > event.registrationClosesAt) return false;
  if (event.endsAt && now > event.endsAt) return false;
  if (!event.endsAt && now > event.startsAt + 24 * 60 * 60 * 1000) return false;
  return true;
}

function eventIsFree(event: Doc<"events">): boolean {
  return !event.priceCents || event.priceCents <= 0;
}



export const listRegistrations = query({
  args: { token: v.string(), eventId: v.id("events") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    await getOwnedEvent(ctx, ctId, args.eventId);
    const regs = await ctx.db
      .query("eventRegistrations")
      .withIndex("by_event", (q) => q.eq("eventId", args.eventId))
      .order("desc")
      .collect();
    const enriched = await Promise.all(
      regs.map(async (r) => {
        const student = r.studentId ? await ctx.db.get(r.studentId) : null;
        const payment = r.paymentId ? await ctx.db.get(r.paymentId) : null;
        const photoUrl = r.photoStorageId ? await resolveStorageRefUrl(ctx, r.photoStorageId) : null;

        let avatarUrl: string | null = null;
        if (student) {
          if (student.imageStorageId) {
            avatarUrl = (await resolveStorageRefUrl(ctx, student.imageStorageId)) ?? null;
          } else if (student.userId) {
            const user = await ctx.db.get(student.userId);
            if (user?.avatarUrl) {
              avatarUrl = (await resolveStorageRefUrl(ctx, user.avatarUrl)) ?? null;
            }
          }
        }

        return {
          ...r,
          photoUrl,
          student: student
            ? {
                _id: student._id,
                name: student.name,
                email: student.email,
                phone: student.phone,
                birthDate: student.birthDate,
                avatarUrl,
              }
            : null,
          payment: payment
            ? {
                _id: payment._id,
                status: payment.status,
                expectedAmount: payment.expectedAmount,
                paidAt: payment.paidAt,
                paymentMethod: payment.paymentMethod,
                cashApprovalStatus: payment.cashApprovalStatus,
              }
            : null,
        };
      }),
    );
    return enriched;
  },
});

export const updateRegistrationPhoto = mutation({
  args: {
    token: v.string(),
    registrationId: v.id("eventRegistrations"),
    photoStorageId: v.optional(v.id("_storage")),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const reg = await ctx.db.get(args.registrationId);
    if (!reg || reg.ctId !== ctId) {
      throw new Error("Inscrição não encontrada.");
    }
    await ctx.db.patch(reg._id, {
      photoStorageId: args.photoStorageId,
      updatedAt: Date.now(),
    });
  },
});

export const approveRegistration = mutation({
  args: { token: v.string(), registrationId: v.id("eventRegistrations") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const reg = await ctx.db.get(args.registrationId);
    if (!reg || reg.ctId !== ctId) throw new Error("Inscrição não encontrada.");
    if (reg.status === "confirmed" || reg.status === "checked_in") return;
    const now = Date.now();
    await ctx.db.patch(reg._id, {
      status: "confirmed",
      confirmedAt: now,
      updatedAt: now,
    });
  },
});

export const rejectRegistration = mutation({
  args: { token: v.string(), registrationId: v.id("eventRegistrations") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const reg = await ctx.db.get(args.registrationId);
    if (!reg || reg.ctId !== ctId) throw new Error("Inscrição não encontrada.");
    const now = Date.now();
    await ctx.db.patch(reg._id, {
      status: "cancelled",
      cancelledAt: now,
      updatedAt: now,
    });
  },
});

export const restoreRegistration = mutation({
  args: { token: v.string(), registrationId: v.id("eventRegistrations") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const reg = await ctx.db.get(args.registrationId);
    if (!reg || reg.ctId !== ctId) throw new Error("Inscrição não encontrada.");
    if (reg.status !== "cancelled") {
      throw new Error("Inscrição não está cancelada.");
    }

    const event = await ctx.db.get(reg.eventId);
    if (!event) throw new Error("Evento não encontrado.");
    if (event.status === "cancelled") {
      throw new Error("Evento cancelado. Não é possível reativar inscrições.");
    }

    const now = Date.now();
    let status: Doc<"eventRegistrations">["status"];

    if (reg.checkInAt) {
      status = "checked_in";
    } else {
      const confirmedCount = await countConfirmedRegistrations(ctx, event._id);
      const overCapacity = event.capacity !== undefined && confirmedCount >= event.capacity;

      if (overCapacity) {
        status = "waitlist";
      } else if (reg.paymentId) {
        const payment = await ctx.db.get(reg.paymentId);
        if (payment?.status === "paid") {
          status = event.requiresApproval ? "pending" : "confirmed";
        } else {
          status = "pending";
        }
      } else if (eventIsFree(event)) {
        status = event.requiresApproval ? "pending" : "confirmed";
      } else {
        status = "pending";
      }
    }

    await ctx.db.patch(reg._id, {
      status,
      cancelledAt: undefined,
      confirmedAt: status === "confirmed" ? (reg.confirmedAt ?? now) : undefined,
      updatedAt: now,
    });

    return { status };
  },
});

export const deleteRegistration = mutation({
  args: { token: v.string(), registrationId: v.id("eventRegistrations") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const reg = await ctx.db.get(args.registrationId);
    if (!reg || reg.ctId !== ctId) throw new Error("Inscrição não encontrada.");

    if (reg.paymentId) {
      const payment = await ctx.db.get(reg.paymentId);
      if (payment?.status === "paid") {
        throw new Error("Inscrição com pagamento confirmado. Cancele ou estorne antes de excluir.");
      }
    }

    const event = await ctx.db.get(reg.eventId);
    if (event?.bracket) {
      const registrationId = reg._id;
      const rounds = event.bracket.rounds.map((round) => ({
        roundIndex: round.roundIndex,
        matches: round.matches.map((match) => {
          const next = { ...match };
          if (next.competitorA === registrationId) next.competitorA = undefined;
          if (next.competitorB === registrationId) next.competitorB = undefined;
          if (next.winner === registrationId) next.winner = undefined;
          return next;
        }),
      }));
      await ctx.db.patch(event._id, {
        bracket: { generatedAt: event.bracket.generatedAt, rounds },
        updatedAt: Date.now(),
      });
    }

    await ctx.db.delete(reg._id);
  },
});

export const registerStudentByAdmin = mutation({
  args: {
    token: v.string(),
    eventId: v.id("events"),
    studentId: v.id("members"),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const event = await ctx.db.get(args.eventId);
    if (!event || event.ctId !== ctId) {
      throw new Error("Evento não encontrado.");
    }
    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== ctId) {
      throw new Error("Aluno não encontrado.");
    }

    const existing = await ctx.db
      .query("eventRegistrations")
      .withIndex("by_event_student", (q) => q.eq("eventId", event._id).eq("studentId", student._id))
      .unique();

    if (existing) {
      if (existing.status !== "cancelled") {
        throw new Error("Este aluno já está inscrito neste evento.");
      }
      const now = Date.now();
      await ctx.db.patch(existing._id, {
        status: "confirmed",
        confirmedAt: now,
        updatedAt: now,
        cancelledAt: undefined,
      });
      return existing._id;
    }

    const checkInToken = generateSecureToken();
    const now = Date.now();
    const registrationId = await ctx.db.insert("eventRegistrations", {
      ctId,
      eventId: event._id,
      studentId: student._id,
      status: "confirmed",
      checkInToken,
      createdAt: now,
      updatedAt: now,
    });
    return registrationId;
  },
});

export const checkInRegistration = mutation({
  args: { token: v.string(), registrationId: v.id("eventRegistrations") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const reg = await ctx.db.get(args.registrationId);
    if (!reg || reg.ctId !== ctId) throw new Error("Inscrição não encontrada.");
    if (reg.status === "cancelled") throw new Error("Inscrição cancelada.");
    const now = Date.now();
    await ctx.db.patch(reg._id, {
      status: "checked_in",
      checkInAt: now,
      updatedAt: now,
    });
  },
});

export const setCompetitionResult = mutation({
  args: {
    token: v.string(),
    registrationId: v.id("eventRegistrations"),
    competitionResult: v.optional(v.string()),
    competitionDivision: v.optional(v.string()),
    competitionWeightKg: v.optional(v.number()),
    competitionHeightCm: v.optional(v.number()),
    belt: v.optional(v.string()),
    team: v.optional(v.string()),
    city: v.optional(v.string()),
    birthDate: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const reg = await ctx.db.get(args.registrationId);
    if (!reg || reg.ctId !== ctId) throw new Error("Inscrição não encontrada.");
    const patch: Record<string, unknown> = { updatedAt: Date.now() };
    if (args.competitionResult !== undefined) patch.competitionResult = args.competitionResult;
    if (args.competitionDivision !== undefined)
      patch.competitionDivision = args.competitionDivision;
    if (args.competitionWeightKg !== undefined)
      patch.competitionWeightKg = args.competitionWeightKg;
    if (args.competitionHeightCm !== undefined)
      patch.competitionHeightCm = args.competitionHeightCm;
    if (args.belt !== undefined) patch.belt = args.belt;
    if (args.team !== undefined) patch.team = args.team;
    if (args.city !== undefined) patch.city = args.city;
    if (args.birthDate !== undefined) patch.birthDate = args.birthDate;
    await ctx.db.patch(reg._id, patch);
  },
});

export const updateRegistrationName = mutation({
  args: {
    token: v.string(),
    registrationId: v.id("eventRegistrations"),
    name: v.string(),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const reg = await ctx.db.get(args.registrationId);
    if (!reg || reg.ctId !== ctId) throw new Error("Inscrição não encontrada.");

    const name = args.name.trim();
    if (!name) throw new Error("Nome inválido.");

    const now = Date.now();
    await ctx.db.patch(reg._id, {
      guestName: name,
      updatedAt: now,
    });

    if (reg.studentId) {
      const student = await ctx.db.get(reg.studentId);
      if (student && student.ctId === ctId) {
        await ctx.db.patch(student._id, { name, updatedAt: now });
      }
    }
  },
});

export const registerInternal = mutation({
  args: {
    token: v.string(),
    eventId: v.id("events"),
    notes: v.optional(v.string()),
    competitionDivision: v.optional(v.string()),
    competitionWeightKg: v.optional(v.number()),
    competitionHeightCm: v.optional(v.number()),
    belt: v.optional(v.string()),
    team: v.optional(v.string()),
    city: v.optional(v.string()),
    birthDate: v.optional(v.string()),
    photoStorageId: v.optional(v.id("_storage")),
  },
  handler: async (ctx, args): Promise<RegisterInternalResult> => {
    const user = await getUserId(ctx, args.token);
    if (!user.ctId) throw new Error("Usuário sem CT.");
    await assertEventsEnabled(ctx, user.ctId);
    const event = await ctx.db.get(args.eventId);
    if (!event || event.ctId !== user.ctId) {
      throw new Error("Evento não encontrado.");
    }
    if (!isRegistrationOpen(event, Date.now())) {
      throw new Error("Inscrições encerradas.");
    }
    const student = await getStudentForUser(ctx, user);
    if (!student) {
      throw new Error("Inscrição interna disponível apenas para alunos.");
    }

    const existing = await ctx.db
      .query("eventRegistrations")
      .withIndex("by_event_student", (q) => q.eq("eventId", event._id).eq("studentId", student._id))
      .unique();
    if (existing && existing.status !== "cancelled") {
      if (existing.paymentId) {
        const payment = await ctx.db.get(existing.paymentId);
        if (payment && payment.status !== "paid") {
          return {
            needsPayment: true,
            registrationId: existing._id,
            priceCents: event.priceCents ?? 0,
          };
        }
      }
      throw new Error("Você já está inscrito neste evento.");
    }

    const free = eventIsFree(event);
    const confirmedCount = await countConfirmedRegistrations(ctx, event._id);
    const overCapacity = event.capacity !== undefined && confirmedCount >= event.capacity;

    let status: Doc<"eventRegistrations">["status"];
    if (overCapacity) {
      status = "waitlist";
    } else if (free) {
      status = event.requiresApproval ? "pending" : "confirmed";
    } else {
      status = "pending";
    }

    const checkInToken = generateSecureToken();
    const now = Date.now();
    const registrationId = await ctx.db.insert("eventRegistrations", {
      ctId: event.ctId,
      eventId: event._id,
      studentId: student._id,
      status,
      notes: args.notes,
      competitionDivision: args.competitionDivision,
      competitionWeightKg: args.competitionWeightKg,
      competitionHeightCm: args.competitionHeightCm,
      belt: args.belt,
      team: args.team,
      city: args.city,
      birthDate: args.birthDate,
      photoStorageId: args.photoStorageId,
      checkInToken,
      confirmedAt: status === "confirmed" ? now : undefined,
      createdAt: now,
      updatedAt: now,
    });

    if (!free && status === "pending") {
      return {
        needsPayment: true,
        registrationId,
        priceCents: event.priceCents ?? 0,
      };
    }

    return { registrationId, status: status as "confirmed" | "pending" | "waitlist" };
  },
});

export const cancelMyRegistration = mutation({
  args: { token: v.string(), registrationId: v.id("eventRegistrations") },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    const reg = await ctx.db.get(args.registrationId);
    if (!reg) throw new Error("Inscrição não encontrada.");
    await assertEventsEnabled(ctx, reg.ctId);
    const student = await getStudentForUser(ctx, user);
    if (!student || reg.studentId !== student._id) {
      throw new Error("Inscrição não pertence ao usuário.");
    }
    if (reg.status === "cancelled") return;
    if (reg.status === "checked_in") {
      throw new Error("Não é possível cancelar após o check-in.");
    }
    const now = Date.now();
    await ctx.db.patch(reg._id, {
      status: "cancelled",
      cancelledAt: now,
      updatedAt: now,
    });
  },
});

export const registerPublic = mutation({
  args: {
    subdomain: v.optional(v.string()),
    customDomain: v.optional(v.string()),
    slug: v.string(),
    name: v.string(),
    email: v.string(),
    phone: v.optional(v.string()),
    notes: v.optional(v.string()),
    competitionDivision: v.optional(v.string()),
    competitionWeightKg: v.optional(v.number()),
    competitionHeightCm: v.optional(v.number()),
    belt: v.optional(v.string()),
    team: v.optional(v.string()),
    city: v.optional(v.string()),
    birthDate: v.optional(v.string()),
    /**
     * Método de pagamento escolhido pelo inscrito quando o evento é pago.
     * - "pix" (default): cliente usa Pix estático configurado no evento/plano.
     * - "cash": criamos imediatamente um `payments` cash pendente; admin
     *   confirma manualmente no painel quando recebe o valor.
     * Ignorado se o evento for gratuito.
     */
    paymentMethod: v.optional(v.union(v.literal("pix"), v.literal("cash"))),
    /**
     * Foto opcional do inscrito. Usada no card de duelo do torneio. Subida
     * pelo formulário público (no caminho de `events.registerPublic`).
     */
    photoStorageId: v.optional(v.id("_storage")),
  },
  handler: async (ctx, args): Promise<RegisterPublicResult> => {
    let ct: Doc<"cts"> | null = null;
    if (args.customDomain) {
      ct = await resolveCtByDomain(ctx, args.customDomain, true);
    } else if (args.subdomain) {
      ct = await resolveCtByDomain(ctx, args.subdomain, false);
    }
    if (!ct) throw new Error("Centro de treinamento não encontrado.");
    await assertEventsEnabled(ctx, ct._id);
    const event = await ctx.db
      .query("events")
      .withIndex("by_ct_slug", (q) => q.eq("ctId", ct!._id).eq("slug", args.slug))
      .unique();
    if (!event) throw new Error("Evento não encontrado.");
    if (event.visibility !== "public") {
      throw new Error("Este evento é apenas para alunos.");
    }
    if (!isRegistrationOpen(event, Date.now())) {
      throw new Error("Inscrições encerradas.");
    }

    const free = eventIsFree(event);
    const confirmedCount = await countConfirmedRegistrations(ctx, event._id);
    const overCapacity = event.capacity !== undefined && confirmedCount >= event.capacity;

    let status: Doc<"eventRegistrations">["status"];
    if (overCapacity) {
      status = "waitlist";
    } else if (free) {
      status = event.requiresApproval ? "pending" : "confirmed";
    } else {
      status = "pending";
    }

    const checkInToken = generateSecureToken();
    const now = Date.now();
    const registrationId = await ctx.db.insert("eventRegistrations", {
      ctId: event.ctId,
      eventId: event._id,
      status,
      guestName: args.name.trim(),
      guestEmail: args.email.trim().toLowerCase(),
      guestPhone: args.phone,
      notes: args.notes,
      competitionDivision: args.competitionDivision,
      competitionWeightKg: args.competitionWeightKg,
      competitionHeightCm: args.competitionHeightCm,
      belt: args.belt,
      team: args.team,
      city: args.city,
      birthDate: args.birthDate,
      photoStorageId: args.photoStorageId,
      checkInToken,
      confirmedAt: status === "confirmed" ? now : undefined,
      createdAt: now,
      updatedAt: now,
    });

    // Fluxo de pagamento em dinheiro: cria o `payments` cash pendente já
    // vinculado à inscrição. Não vai pelo checkout do MP.
    if (!free && status === "pending" && args.paymentMethod === "cash") {
      const priceCents = event.priceCents ?? 0;
      const referenceMonth = new Date(now).toISOString().slice(0, 7);
      const dueDate = new Date(now).toISOString().slice(0, 10);
      const paymentId = await ctx.db.insert("payments", {
        ctId: event.ctId,
        // Sem studentId — inscrição pública guest.
        referenceMonth,
        type: "event",
        eventId: event._id,
        eventRegistrationId: registrationId,
        expectedAmount: priceCents / 100,
        paidAmount: 0,
        dueDate,
        status: "pending",
        paymentMethod: "cash",
        cashApprovalStatus: "pending",
        createdAt: now,
        updatedAt: now,
      });
      await ctx.db.patch(registrationId, {
        paymentId,
        amountPaid: priceCents,
        updatedAt: now,
      });
      return {
        cashPending: true,
        registrationId,
        priceCents,
        eventSlug: event.slug,
      };
    }

    if (!free && status === "pending") {
      return {
        needsPayment: true,
        registrationId,
        priceCents: event.priceCents ?? 0,
        eventSlug: event.slug,
      };
    }
    return {
      registrationId,
      status: status as "confirmed" | "pending" | "waitlist",
      eventSlug: event.slug,
    };
  },
});

export const getRegistrationPublic = query({
  args: { registrationId: v.id("eventRegistrations") },
  handler: async (ctx, args) => {
    const reg = await ctx.db.get(args.registrationId);
    if (!reg) return null;
    const event = await ctx.db.get(reg.eventId);
    const ct = event ? await ctx.db.get(event.ctId) : null;
    if (!ct?.eventsEnabled) return null;
    const payment = reg.paymentId ? await ctx.db.get(reg.paymentId) : null;
    return {
      registration: {
        _id: reg._id,
        status: reg.status,
        guestName: reg.guestName,
        guestEmail: reg.guestEmail,
        checkInToken: reg.checkInToken,
        amountPaid: reg.amountPaid,
      },
      event: event
        ? {
            _id: event._id,
            title: event.title,
            slug: event.slug,
            startsAt: event.startsAt,
            endsAt: event.endsAt,
            location: event.location,
            type: event.type,
            priceCents: event.priceCents ?? 0,
          }
        : null,
      ct: ct
        ? {
            _id: ct._id,
            name: ct.name,
            logoUrl: ct.logoUrl,
            subdomain: ct.subdomain,
            customDomain: ct.customDomain,
          }
        : null,
      payment: payment
        ? {
            _id: payment._id,
            status: payment.status,
            expectedAmount: payment.expectedAmount,
          }
        : null,
    };
  },
});

export const findByCheckInToken = query({
  args: { token: v.string(), checkInToken: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const reg = await ctx.db
      .query("eventRegistrations")
      .withIndex("by_check_in_token", (q) => q.eq("checkInToken", args.checkInToken))
      .unique();
    if (!reg || reg.ctId !== ctId) return null;
    const event = await ctx.db.get(reg.eventId);
    const student = reg.studentId ? await ctx.db.get(reg.studentId) : null;
    return {
      registration: reg,
      event,
      student: student ? { _id: student._id, name: student.name, email: student.email } : null,
    };
  },
});