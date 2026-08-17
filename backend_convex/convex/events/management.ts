import { v } from "convex/values";

import {
  mutation,
  type QueryCtx,
  type MutationCtx,
} from "../_generated/server";

import {
  getUserId,
  getAuthAdminCTId,
  assertEventsEnabled,
} from "../utils";


import type { Doc, Id } from "../_generated/dataModel";


function slugify(text: string): string {
  return text
    .toString()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .trim()
    .replace(/\s+/g, '-')
    .replace(/[^\w-]+/g, '')
    .replace(/--+/g, '-');
}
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

const eventBaseArgs = {
  title: v.string(),
  description: v.optional(v.string()),
  type: eventTypeValidator,
  startsAt: v.number(),
  endsAt: v.optional(v.number()),
  location: v.optional(v.string()),
  cardEdition: v.optional(v.string()),
  coverStorageId: v.optional(v.id("_storage")),
  visibility: eventVisibilityValidator,
  capacity: v.optional(v.number()),
  registrationOpensAt: v.optional(v.number()),
  registrationClosesAt: v.optional(v.number()),
  priceCents: v.optional(v.number()),
  allowCoupons: v.optional(v.boolean()),
  requiresApproval: v.optional(v.boolean()),
  modalityFilters: v.optional(v.array(v.string())),
  categoryFilters: v.optional(v.array(v.id("categories"))),
  eligibleLevels: v.optional(v.array(v.string())),
  targetLevel: v.optional(v.string()),
  sponsorOverrides: v.optional(v.array(sponsorItemValidator)),
};

async function getAuthAdminCTIdWithEvents(
  ctx: QueryCtx | MutationCtx,
  token: string,
): Promise<Id<"cts">> {
  const ctId = await getAuthAdminCTId(ctx, token);
  await assertEventsEnabled(ctx, ctId);
  return ctId;
}

async function ensureUniqueSlug(
  ctx: QueryCtx | MutationCtx,
  ctId: Id<"cts">,
  base: string,
  ignoreId?: Id<"events">,
): Promise<string> {
  const root = slugify(base);
  let candidate = root;
  let suffix = 2;
  // eslint-disable-next-line no-constant-condition
  while (true) {
    const existing = await ctx.db
      .query("events")
      .withIndex("by_ct_slug", (q) => q.eq("ctId", ctId).eq("slug", candidate))
      .unique();
    if (!existing || existing._id === ignoreId) {
      return candidate;
    }
    candidate = `${root}-${suffix++}`;
    if (suffix > 200) {
      return `${root}-${Date.now()}`;
    }
  }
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






function shuffleDeterministic<T>(arr: T[], seed: string): T[] {
  let h = 2166136261;
  for (let i = 0; i < seed.length; i++) {
    h ^= seed.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  const rng = () => {
    h = Math.imul(h ^ (h >>> 15), 2246822507);
    h = Math.imul(h ^ (h >>> 13), 3266489909);
    h ^= h >>> 16;
    return (h >>> 0) / 4294967296;
  };
  const out = arr.slice();
  for (let i = out.length - 1; i > 0; i--) {
    const j = Math.floor(rng() * (i + 1));
    [out[i], out[j]] = [out[j], out[i]];
  }
  return out;
}

export const createEvent = mutation({
  args: {
    token: v.string(),
    ...eventBaseArgs,
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const user = await getUserId(ctx, args.token);

    if (args.endsAt && args.endsAt < args.startsAt) {
      throw new Error("Término do evento não pode ser anterior ao início.");
    }
    if (
      args.priceCents !== undefined &&
      (args.priceCents < 0 || !Number.isFinite(args.priceCents))
    ) {
      throw new Error("Preço inválido.");
    }
    if (args.capacity !== undefined && args.capacity <= 0) {
      throw new Error("Capacidade deve ser maior que zero.");
    }

    const slug = await ensureUniqueSlug(ctx, ctId, args.title);
    const now = Date.now();

    const id = await ctx.db.insert("events", {
      ctId,
      type: args.type,
      title: args.title.trim(),
      description: args.description,
      slug,
      startsAt: args.startsAt,
      endsAt: args.endsAt,
      location: args.location,
      cardEdition: args.cardEdition?.trim() || undefined,
      coverStorageId: args.coverStorageId,
      status: "draft",
      visibility: args.visibility,
      capacity: args.capacity,
      registrationOpensAt: args.registrationOpensAt,
      registrationClosesAt: args.registrationClosesAt,
      priceCents: args.priceCents,
      allowCoupons: args.allowCoupons,
      requiresApproval: args.requiresApproval,
      modalityFilters: args.modalityFilters,
      categoryFilters: args.categoryFilters,
      eligibleLevels: args.eligibleLevels,
      targetLevel: args.targetLevel,
      sponsorOverrides: args.sponsorOverrides,
      createdAt: now,
      updatedAt: now,
      createdBy: user._id,
    });
    return id;
  },
});

export const updateEvent = mutation({
  args: {
    token: v.string(),
    id: v.id("events"),
    title: v.optional(v.string()),
    description: v.optional(v.string()),
    startsAt: v.optional(v.number()),
    endsAt: v.optional(v.number()),
    location: v.optional(v.string()),
    cardEdition: v.optional(v.string()),
    coverStorageId: v.optional(v.id("_storage")),
    visibility: v.optional(eventVisibilityValidator),
    capacity: v.optional(v.number()),
    registrationOpensAt: v.optional(v.number()),
    registrationClosesAt: v.optional(v.number()),
    priceCents: v.optional(v.number()),
    allowCoupons: v.optional(v.boolean()),
    requiresApproval: v.optional(v.boolean()),
    modalityFilters: v.optional(v.array(v.string())),
    categoryFilters: v.optional(v.array(v.id("categories"))),
    eligibleLevels: v.optional(v.array(v.string())),
    targetLevel: v.optional(v.string()),
    sponsorOverrides: v.optional(v.array(sponsorItemValidator)),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const event = await getOwnedEvent(ctx, ctId, args.id);

    const patch: Record<string, unknown> = { updatedAt: Date.now() };
    if (args.title !== undefined) {
      const title = args.title.trim();
      if (!title) throw new Error("Título é obrigatório.");
      patch.title = title;
      if (slugify(title) !== event.slug.split(/-\d+$/)[0]) {
        patch.slug = await ensureUniqueSlug(ctx, ctId, title, event._id);
      }
    }
    // Campos obrigatórios: só atualizam quando enviados (nunca clareiam).
    if (args.startsAt !== undefined) patch.startsAt = args.startsAt;
    if (args.visibility !== undefined) patch.visibility = args.visibility;

    // Campos opcionais: sempre patcham com o valor enviado (incluindo undefined),
    // permitindo que o admin LIMPE um valor previamente definido (ex.: remover
    // data de início das inscrições, capacidade, preço etc.).
    // Convex aceita `undefined` em `db.patch` para remover o campo do documento.
    patch.description = args.description;
    patch.endsAt = args.endsAt;
    patch.location = args.location;
    patch.cardEdition = args.cardEdition?.trim() || undefined;
    patch.coverStorageId = args.coverStorageId;
    patch.capacity = args.capacity;
    patch.registrationOpensAt = args.registrationOpensAt;
    patch.registrationClosesAt = args.registrationClosesAt;
    patch.priceCents = args.priceCents;
    patch.allowCoupons = args.allowCoupons;
    patch.requiresApproval = args.requiresApproval;
    patch.modalityFilters = args.modalityFilters;
    patch.categoryFilters = args.categoryFilters;
    patch.eligibleLevels = args.eligibleLevels;
    patch.targetLevel = args.targetLevel;
    patch.sponsorOverrides = args.sponsorOverrides;

    await ctx.db.patch(args.id, patch);
  },
});

export const publishEvent = mutation({
  args: { token: v.string(), id: v.id("events") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const event = await getOwnedEvent(ctx, ctId, args.id);
    if (event.status === "cancelled") {
      throw new Error("Evento cancelado. Crie um novo para publicar.");
    }
    if (event.status === "completed") {
      throw new Error("Evento já foi concluído.");
    }
    const now = Date.now();
    await ctx.db.patch(args.id, {
      status: "published",
      publishedAt: now,
      updatedAt: now,
    });

    // Notificar alunos elegíveis do CT (best-effort)
    try {
      const students = await ctx.db
        .query("members")
        .withIndex("by_ct_student_status", (q) => q.eq("ctId", ctId).eq("studentStatus", "active"))
        .collect();
      for (const student of students) {
        if (!student.userId) continue;
        if (event.modalityFilters && event.modalityFilters.length > 0) {
          const category = student.categoryId ? await ctx.db.get(student.categoryId) : null;
          const matches = category?.modalities?.some((m) => event.modalityFilters!.includes(m));
          if (!matches) continue;
        }
        if (event.categoryFilters && event.categoryFilters.length > 0) {
          if (!student.categoryId || !event.categoryFilters.includes(student.categoryId)) {
            continue;
          }
        }
        await ctx.db.insert("notifications", {
          userId: student.userId,
          title: `Novo evento: ${event.title}`,
          message: `Confira o evento ${event.title} programado para ${new Date(event.startsAt).toLocaleDateString("pt-BR")}.`,
          type: "info",
          status: "unread",
          link: "/meus-eventos",
          createdAt: Date.now(),
        });
      }
    } catch (err) {
      console.error("[events.publish] erro ao notificar alunos:", err);
    }
  },
});

export const cancelEvent = mutation({
  args: { token: v.string(), id: v.id("events") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const event = await getOwnedEvent(ctx, ctId, args.id);
    const now = Date.now();
    await ctx.db.patch(args.id, {
      status: "cancelled",
      cancelledAt: now,
      updatedAt: now,
    });
    const regs = await ctx.db
      .query("eventRegistrations")
      .withIndex("by_event", (q) => q.eq("eventId", event._id))
      .collect();
    for (const r of regs) {
      if (r.status === "cancelled") continue;
      await ctx.db.patch(r._id, {
        status: "cancelled",
        cancelledAt: now,
        updatedAt: now,
      });
    }
  },
});

export const completeEvent = mutation({
  args: { token: v.string(), id: v.id("events") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    await getOwnedEvent(ctx, ctId, args.id);
    const now = Date.now();
    await ctx.db.patch(args.id, {
      status: "completed",
      completedAt: now,
      updatedAt: now,
    });
  },
});

export const deleteEvent = mutation({
  args: { token: v.string(), id: v.id("events") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const event = await getOwnedEvent(ctx, ctId, args.id);
    const regs = await ctx.db
      .query("eventRegistrations")
      .withIndex("by_event", (q) => q.eq("eventId", event._id))
      .collect();
    const hasPaid = regs.some((r) => r.paymentId && r.status !== "cancelled");
    if (hasPaid) {
      throw new Error("Evento possui inscrições pagas. Cancele em vez de excluir.");
    }
    for (const r of regs) {
      await ctx.db.delete(r._id);
    }
    const grads = await ctx.db
      .query("eventGraduations")
      .withIndex("by_event", (q) => q.eq("eventId", event._id))
      .collect();
    for (const g of grads) {
      await ctx.db.delete(g._id);
    }
    await ctx.db.delete(event._id);
  },
});

export const generateTournamentBracket = mutation({
  args: { token: v.string(), eventId: v.id("events") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const event = await getOwnedEvent(ctx, ctId, args.eventId);
    if (event.type !== "tournament") {
      throw new Error("Apenas torneios podem ter chaveamento.");
    }

    const confirmed = await ctx.db
      .query("eventRegistrations")
      .withIndex("by_event_status", (q) => q.eq("eventId", event._id).eq("status", "confirmed"))
      .collect();
    const checkedIn = await ctx.db
      .query("eventRegistrations")
      .withIndex("by_event_status", (q) => q.eq("eventId", event._id).eq("status", "checked_in"))
      .collect();
    const all = [...confirmed, ...checkedIn];
    if (all.length < 2) {
      throw new Error("É necessário ao menos 2 inscritos confirmados.");
    }

    const shuffled = shuffleDeterministic(all, event._id.toString());

    // Próxima potência de 2.
    let bracketSize = 1;
    while (bracketSize < shuffled.length) bracketSize *= 2;
    const padded: (Id<"eventRegistrations"> | undefined)[] = [
      ...shuffled.map((r) => r._id),
      ...Array(bracketSize - shuffled.length).fill(undefined),
    ];

    const rounds: {
      roundIndex: number;
      matches: {
        matchId: string;
        competitorA?: Id<"eventRegistrations">;
        competitorB?: Id<"eventRegistrations">;
        winner?: Id<"eventRegistrations">;
      }[];
    }[] = [];

    // Round 0 — pares iniciais.
    const round0 = [];
    for (let i = 0; i < padded.length; i += 2) {
      const a = padded[i];
      const b = padded[i + 1];
      // Auto-avança quando há BYE.
      const winner = !b ? a : !a ? b : undefined;
      round0.push({
        matchId: `r0m${i / 2}`,
        competitorA: a,
        competitorB: b,
        winner,
      });
    }
    rounds.push({ roundIndex: 0, matches: round0 });

    // Rodadas subsequentes — slots vazios; auto-promove winners de BYEs.
    let prev = round0;
    let roundIndex = 1;
    while (prev.length > 1) {
      const matches = [];
      for (let i = 0; i < prev.length; i += 2) {
        const a = prev[i]?.winner;
        const b = prev[i + 1]?.winner;
        const winner = !b ? a : !a ? b : undefined;
        matches.push({
          matchId: `r${roundIndex}m${i / 2}`,
          competitorA: a,
          competitorB: b,
          winner,
        });
      }
      rounds.push({ roundIndex, matches });
      prev = matches;
      roundIndex++;
    }

    await ctx.db.patch(event._id, {
      bracket: { generatedAt: Date.now(), rounds },
      updatedAt: Date.now(),
    });
  },
});

export const setMatchResult = mutation({
  args: {
    token: v.string(),
    eventId: v.id("events"),
    matchId: v.string(),
    winnerId: v.optional(v.id("eventRegistrations")),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const event = await getOwnedEvent(ctx, ctId, args.eventId);
    if (event.type !== "tournament" || !event.bracket) {
      throw new Error("Chaveamento não encontrado.");
    }

    const rounds = event.bracket.rounds.map((r) => ({
      roundIndex: r.roundIndex,
      matches: r.matches.map((m) => ({ ...m })),
    }));

    let found = false;
    let foundRound = -1;
    let foundMatchIdx = -1;
    for (let r = 0; r < rounds.length; r++) {
      const idx = rounds[r].matches.findIndex((m) => m.matchId === args.matchId);
      if (idx >= 0) {
        rounds[r].matches[idx].winner = args.winnerId;
        found = true;
        foundRound = r;
        foundMatchIdx = idx;
        break;
      }
    }
    if (!found) throw new Error("Partida não encontrada.");

    // Propaga para próximas rodadas.
    let r = foundRound;
    let matchIdx = foundMatchIdx;
    while (r + 1 < rounds.length) {
      const next = rounds[r + 1];
      const nextMatchIdx = Math.floor(matchIdx / 2);
      const slotIsA = matchIdx % 2 === 0;
      const currentWinner = rounds[r].matches[matchIdx].winner;
      if (slotIsA) {
        next.matches[nextMatchIdx].competitorA = currentWinner;
      } else {
        next.matches[nextMatchIdx].competitorB = currentWinner;
      }
      // Se a alteração invalida o vencedor da rodada seguinte, limpa.
      const m = next.matches[nextMatchIdx];
      if (m.winner && m.winner !== m.competitorA && m.winner !== m.competitorB) {
        m.winner = undefined;
      }
      r++;
      matchIdx = nextMatchIdx;
    }

    await ctx.db.patch(event._id, {
      bracket: { generatedAt: event.bracket.generatedAt, rounds },
      updatedAt: Date.now(),
    });

    // Persiste em metadata do registration vencedor caso a partida seja final.
    if (args.winnerId && foundRound === rounds.length - 1 && foundMatchIdx === 0) {
      const winnerReg = await ctx.db.get(args.winnerId);
      if (winnerReg) {
        await ctx.db.patch(args.winnerId, {
          competitionResult: "champion",
          updatedAt: Date.now(),
        });
      }
    }
  },
});

export const approveEventCashPayment = mutation({
  args: { token: v.string(), registrationId: v.id("eventRegistrations") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTIdWithEvents(ctx, args.token);
    const reg = await ctx.db.get(args.registrationId);
    if (!reg || reg.ctId !== ctId) {
      throw new Error("Inscrição não encontrada.");
    }
    if (!reg.paymentId) {
      throw new Error("Inscrição sem pagamento vinculado.");
    }
    const payment = await ctx.db.get(reg.paymentId);
    if (!payment) {
      throw new Error("Pagamento não encontrado.");
    }
    if (payment.paymentMethod !== "cash") {
      throw new Error("Pagamento não é em dinheiro.");
    }
    if (payment.status === "paid") {
      throw new Error("Pagamento já está confirmado.");
    }

    const now = Date.now();
    const paidAt = new Date(now).toISOString();
    await ctx.db.patch(payment._id, {
      status: "paid",
      paidAmount: payment.expectedAmount,
      paidAt,
      cashApprovalStatus: "approved",
      updatedAt: now,
    });

    const event = await ctx.db.get(reg.eventId);
    const requiresApproval = event?.requiresApproval ?? false;
    if (reg.status === "pending" && !requiresApproval) {
      await ctx.db.patch(reg._id, {
        status: "confirmed",
        confirmedAt: now,
        updatedAt: now,
      });
    } else {
      await ctx.db.patch(reg._id, {
        updatedAt: now,
      });
    }
  },
});