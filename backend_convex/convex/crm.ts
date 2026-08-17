// @ts-nocheck
import { v } from "convex/values";
import { paginationOptsValidator } from "convex/server";
import { mutation, query, action } from "./_generated/server";
import type { MutationCtx, QueryCtx } from "./_generated/server";
import { api, internal } from "./_generated/api";
import type { Doc, Id } from "./_generated/dataModel";
import {
  assertAdminAccess,
  assertSuperAdminPassword,
  createAdminSessionRecord,
  generateSecureToken,
  isValidAdminSession,
} from "./utils";
import { crmLeadStatusValidator } from "./lib/crmLeadLogic";
import {
  buildLeadPatchWithStatus,
  getLeadCtContext,
  getLeadPilot,
  recordStatusHistory,
  recomputeLeadDerivedFields,
  resolveLeadCt,
} from "./lib/crmLeadDb";
import {
  computePilotJourneySteps,
  normalizeLeadStatus,
  suggestNextAction,
} from "./lib/crmLeadLogic";
import {
  createAdminInvitationForEmail,
  hasAdminUserWithEmail,
  normalizeLeadEmail,
} from "./lib/invitationHelpers";

type DbCtx = QueryCtx | MutationCtx;

async function checkAdmin(ctx: any, password: string, token?: string) {
  await assertAdminAccess(ctx, password, token);
}

async function findPendingInvitationForEmail(ctx: DbCtx, email: string) {
  return await ctx.db
    .query("invitations")
    .withIndex("by_email", (q) => q.eq("email", normalizeLeadEmail(email)))
    .filter((q) => q.eq(q.field("status"), "pending"))
    .order("desc")
    .first();
}

async function createPendingInvitationForEmail(
  ctx: MutationCtx,
  email: string,
  options?: { phone?: string },
) {
  const { token } = await createAdminInvitationForEmail(ctx, {
    email,
    phone: options?.phone,
    sendEmail: false,
  });
  return token;
}

/**
 * E-mail pode existir em vários CTs (ex.: aluno em um CT e admin em outro).
 * Para o CRM, prioriza o usuário admin vinculado ao convite/CT do lead.
 */
async function findUserForCrmLead(
  ctx: DbCtx,
  email: string,
  invitation?: Doc<"invitations"> | null,
): Promise<Doc<"users"> | null> {
  const normalized = normalizeLeadEmail(email);

  if (invitation?.ctId) {
    const scoped = await ctx.db
      .query("users")
      .withIndex("by_ct_email", (q) => q.eq("ctId", invitation.ctId!).eq("email", normalized))
      .unique();
    if (scoped) return scoped;
  }

  const usersByNormalized = await ctx.db
    .query("users")
    .withIndex("by_email", (q) => q.eq("email", normalized))
    .collect();

  const users =
    usersByNormalized.length > 0
      ? usersByNormalized
      : await ctx.db
          .query("users")
          .withIndex("by_email", (q) => q.eq("email", email))
          .collect();

  if (users.length === 0) return null;
  if (users.length === 1) return users[0];

  const admins = users.filter((u) => u.role === "admin");
  if (admins.length > 0) {
    return admins.sort((a, b) => b.createdAt - a.createdAt)[0];
  }

  return users.sort((a, b) => b.createdAt - a.createdAt)[0];
}

export const createAdminSession = mutation({
  args: { password: v.string() },
  handler: async (ctx, args) => {
    assertSuperAdminPassword(args.password);
    const sessionToken = await createAdminSessionRecord(ctx);
    return { sessionToken };
  },
});

export const verifyAdminSession = query({
  args: { sessionToken: v.string() },
  handler: async (ctx, args) => {
    return await isValidAdminSession(ctx, args.sessionToken);
  },
});

const leadStatus = crmLeadStatusValidator;

const approachChannel = v.union(
  v.literal("WhatsApp"),
  v.literal("Instagram"),
  v.literal("Telefone"),
  v.literal("Email"),
  v.literal("Presencial"),
  v.literal("Indicação"),
  v.literal("Outros"),
);

export const createLead = mutation({
  args: {
    adminPassword: v.string(),
    name: v.string(),
    email: v.optional(v.string()),
    modalities: v.array(v.string()),
    city: v.string(),
    status: leadStatus,
    whatsapp: v.string(),
    instagram: v.string(),
    approachChannel: v.optional(approachChannel),
  },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);
    const { adminPassword, ...leadData } = args;

    const normalizedStatus = normalizeLeadStatus(args.status);
    const leadId = await ctx.db.insert("crmLeads", {
      ...leadData,
      status: normalizedStatus,
      nextAction: suggestNextAction(normalizedStatus),
      nextActionDate: Date.now(),
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });

    await recordStatusHistory(ctx, leadId, undefined, normalizedStatus);
    await recomputeLeadDerivedFields(ctx, leadId);

    return leadId;
  },
});

export const updateLead = mutation({
  args: {
    adminPassword: v.string(),
    id: v.id("crmLeads"),
    name: v.optional(v.string()),
    email: v.optional(v.string()),
    modalities: v.optional(v.array(v.string())),
    city: v.optional(v.string()),
    status: v.optional(leadStatus),
    whatsapp: v.optional(v.string()),
    instagram: v.optional(v.string()),
    approachChannel: v.optional(approachChannel),
  },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);
    const { adminPassword, id, ...updates } = args;

    const existingLead = await ctx.db.get(id);
    if (!existingLead) throw new Error("Lead não encontrado");

    const patch: Record<string, unknown> = { ...updates, updatedAt: Date.now() };
    if (updates.status) {
      const normalized = normalizeLeadStatus(updates.status, existingLead);
      patch.status = normalized;
      if (normalized !== existingLead.status) {
        await recordStatusHistory(ctx, id, existingLead.status, normalized);
        Object.assign(
          patch,
          buildLeadPatchWithStatus(existingLead, normalized, {
            setNextAction: !existingLead.nextAction,
          }),
        );
      }
    }

    await ctx.db.patch(id, patch as Partial<Doc<"crmLeads">>);
    await recomputeLeadDerivedFields(ctx, id);
  },
});

export const listLeads = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);
    return await ctx.db.query("crmLeads").order("desc").collect();
  },
});

export const listLeadsPaginated = query({
  args: {
    adminPassword: v.string(),
    paginationOpts: paginationOptsValidator,
    search: v.optional(v.string()),
    status: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);
    const search = args.search?.toLowerCase().trim() ?? "";
    const statusFilter = args.status && args.status !== "all" ? args.status : undefined;

    let query = ctx.db.query("crmLeads").order("desc");

    if (statusFilter) {
      // Usar filtro nativo
      query = query.filter((q) => q.eq(q.field("status"), statusFilter));
    }

    if (search) {
      // Usar filtro nativo com string.includes (em Convex filter expressions)
      // Convex filter expression não suporta .includes() diretamente, 
      // então buscaremos via paginação e filtraremos localmente, 
      // mas mantendo a interface de paginação.
      // Como o searchFilter é raro, vamos pegar paginado nativo,
      // e o Convex suporta filtro em memória dentro da função handler.
      // Porém, para não sobrecarregar, vamos aplicar a busca após o fetch caso não consigamos via Query.
      // A forma correta no Convex sem search index é usar um `.filter()` manual ou Search Index.
      // Como não temos Search Index ainda, vamos criar um filtro primitivo na memória apenas se houver busca
      // O ideal seria criar um searchIndex no schema.ts e usar .withSearchIndex,
      // mas por enquanto, vamos usar uma gambiarra aceitável para o Convex.
      
      const allLeads = await ctx.db.query("crmLeads").order("desc").collect();
      let filtered = allLeads;
      if (statusFilter) {
        filtered = filtered.filter((l) => l.status === statusFilter);
      }
      filtered = filtered.filter(
        (l) =>
          l.name.toLowerCase().includes(search) ||
          (l.email?.toLowerCase().includes(search) ?? false) ||
          l.city.toLowerCase().includes(search),
      );

      const { numItems, cursor } = args.paginationOpts;
      const start = cursor ? parseInt(cursor, 10) : 0;
      const page = filtered.slice(start, start + numItems);
      const nextIndex = start + numItems;
      return {
        page,
        isDone: nextIndex >= filtered.length,
        continueCursor: String(nextIndex),
      };
    }

    // Paginação Estrita NATIVA para a visualização padrão (sem pesquisa)
    return await query.paginate(args.paginationOpts);
  },
});

export const getLead = query({
  args: { adminPassword: v.string(), id: v.id("crmLeads") },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);
    const lead = await ctx.db.get(args.id);
    if (!lead) return null;

    const notes = await ctx.db
      .query("crmNotes")
      .withIndex("by_lead", (q) => q.eq("leadId", args.id))
      .order("desc")
      .collect();

    const history = await ctx.db
      .query("crmStatusHistory")
      .withIndex("by_lead", (q) => q.eq("leadId", args.id))
      .order("desc")
      .collect();

    // Buscar convite pelo e-mail se houver
    let invitation = null;
    let ct = null;
    let onboarding = null;
    let user = null;

    if (lead.email) {
      invitation = await findPendingInvitationForEmail(ctx, lead.email);

      user = await findUserForCrmLead(ctx, lead.email, invitation);

      if (user?.ctId) {
        ct = await ctx.db.get(user.ctId);
        if (ct) {
          onboarding = await ctx.db
            .query("ctOnboarding")
            .withIndex("by_ct", (q) => q.eq("ctId", ct!._id))
            .unique();
        }
      }
    }

    return { ...lead, notes, history, invitation, ct, onboarding, user };
  },
});

export const updateLeadSubdomain = mutation({
  args: {
    adminPassword: v.string(),
    leadId: v.id("crmLeads"),
    subdomain: v.string(),
  },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);

    const lead = await ctx.db.get(args.leadId);
    if (!lead) throw new Error("Lead não encontrado");

    await ctx.db.patch(args.leadId, {
      subdomain: args.subdomain,
      updatedAt: Date.now(),
    });

    return { success: true };
  },
});

export const addNote = mutation({
  args: {
    adminPassword: v.string(),
    leadId: v.id("crmLeads"),
    content: v.string(),
  },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);
    return await ctx.db.insert("crmNotes", {
      leadId: args.leadId,
      content: args.content,
      createdAt: Date.now(),
    });
  },
});

export const deleteLead = mutation({
  args: { adminPassword: v.string(), id: v.id("crmLeads") },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);

    // Delete related notes and history
    const notes = await ctx.db
      .query("crmNotes")
      .withIndex("by_lead", (q) => q.eq("leadId", args.id))
      .collect();
    for (const note of notes) await ctx.db.delete(note._id);

    const history = await ctx.db
      .query("crmStatusHistory")
      .withIndex("by_lead", (q) => q.eq("leadId", args.id))
      .collect();
    for (const item of history) await ctx.db.delete(item._id);

    await ctx.db.delete(args.id);
  },
});

export const getMetrics = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);
    const leads = await ctx.db.query("crmLeads").collect();

    const counts: Record<string, number> = {};

    const STATUS_OPTIONS = [
      "Não contatado",
      "Contatado",
      "Sem resposta",
      "Em negociação",
      "Piloto",
      "Fechado",
      "Já possui sistema",
      "Sem interesse",
    ];

    STATUS_OPTIONS.forEach((status) => {
      counts[status] = 0;
    });

    leads.forEach((lead) => {
      counts[lead.status]++;
    });

    // Transform to array to avoid invalid character issues in object keys
    const statusCounts = Object.entries(counts).map(([name, value]) => ({
      name,
      value,
    }));

    return {
      totalLeads: leads.length,
      statusCounts,
      conversionRate: leads.length > 0 ? (counts["Fechado"] / leads.length) * 100 : 0,
    };
  },
});

export const resetLeadCtAndUser = mutation({
  // Mutation para resetar lead, CT e usuário (usado no painel admin)
  args: {
    adminPassword: v.string(),
    leadId: v.id("crmLeads"),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const lead = await ctx.db.get(args.leadId);
    if (!lead) throw new Error("Lead não encontrado");

    // 1. Identificar CT e Usuário
    const ct = await resolveLeadCt(ctx, lead);

    if (ct) {
      // 2. Apagar dados relacionados ao CT (lógica similar ao deleteCT)
      const tablesWithCTId = [
        "plans",
        "categories",
        "students",
        "payments",
        "discountCoupons",
        "discountCouponUses",
        "charges",
        "studentInvites",
        "ctOnboarding",
        "onboardingEvents",
        "enrollments",
        "invitations",
        "attendance",
        "studentTestimonials",
      ];

      for (const table of tablesWithCTId) {
        try {
          const records = await ctx.db
            .query(table as any)
            .withIndex("by_ct", (q: any) => q.eq("ctId", ct._id))
            .collect();

          for (const record of records) {
            await ctx.db.delete(record._id);
          }
        } catch (e) {
          // Algumas tabelas podem não ter o índice by_ct ou não existir no schema atualizado
          console.error(`Erro ao limpar tabela ${table}:`, e);
        }
      }

      // Deletar usuários e sessões
      const users = await ctx.db
        .query("users")
        .withIndex("by_ct", (q) => q.eq("ctId", ct._id))
        .collect();

      for (const user of users) {
        const sessions = await ctx.db
          .query("sessions")
          .withIndex("by_user", (q) => q.eq("userId", user._id))
          .collect();

        for (const session of sessions) {
          await ctx.db.delete(session._id);
        }
        await ctx.db.delete(user._id);
      }

      // Finalmente deletar o CT
      await ctx.db.delete(ct._id);
    }

    // 3. Gerar novo convite de primeiro acesso (revoga convites anteriores, inclusive aceitos)
    let inviteToken: string | undefined;
    if (lead.email) {
      inviteToken = await createPendingInvitationForEmail(ctx, lead.email, {
        phone: lead.whatsapp,
      });
    }

    // 4. Resetar flags do Lead (mantém acesso criado se houver novo convite)
    const resetPatch: Record<string, unknown> = {
      linkSentToStudents: false,
      studentsRegistered: false,
      realPixHappened: false,
      subdomain: undefined,
      updatedAt: Date.now(),
    };

    if (inviteToken) {
      const newStatus = "acesso_criado";
      if (normalizeLeadStatus(lead.status, lead) !== newStatus) {
        await recordStatusHistory(ctx, args.leadId, lead.status, newStatus);
      }
      Object.assign(resetPatch, {
        ...buildLeadPatchWithStatus(lead, newStatus),
        accessCreated: true,
      });
    } else {
      resetPatch.accessCreated = false;
    }

    await ctx.db.patch(args.leadId, resetPatch);

    // 5. Registrar no histórico
    await ctx.db.insert("crmNotes", {
      leadId: args.leadId,
      content: inviteToken
        ? "Reset total realizado: CT, usuários e dados apagados. Novo convite de primeiro acesso gerado."
        : "Reset total realizado: CT, Usuários e dados apagados. O lead pode recomeçar do zero.",
      createdAt: Date.now(),
    });

    await recomputeLeadDerivedFields(ctx, args.leadId);

    return {
      success: true,
      inviteToken,
      email: lead.email,
    };
  },
});

export const importLeads = mutation({
  args: {
    adminPassword: v.string(),
    leads: v.array(
      v.object({
        name: v.string(),
        email: v.optional(v.string()),
        modalities: v.array(v.string()),
        city: v.string(),
        status: leadStatus,
        whatsapp: v.string(),
        instagram: v.string(),
        approachChannel: v.optional(approachChannel),
      }),
    ),
  },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);
    for (const lead of args.leads) {
      const normalizedStatus = normalizeLeadStatus(lead.status);
      const leadId = await ctx.db.insert("crmLeads", {
        ...lead,
        status: normalizedStatus,
        nextAction: suggestNextAction(normalizedStatus),
        nextActionDate: Date.now(),
        createdAt: Date.now(),
        updatedAt: Date.now(),
      });

      await recordStatusHistory(ctx, leadId, undefined, normalizedStatus);
      await recomputeLeadDerivedFields(ctx, leadId);
    }
  },
});

export const sendLeadAccessEmail = mutation({
  args: {
    adminPassword: v.string(),
    leadId: v.id("crmLeads"),
  },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);

    const lead = await ctx.db.get(args.leadId);
    if (!lead) throw new Error("Lead não encontrado");
    if (!lead.email) throw new Error("Lead não possui e-mail cadastrado");

    if (await hasAdminUserWithEmail(ctx, lead.email)) {
      throw new Error("Este e-mail já está cadastrado como administrador de um CT.");
    }

    await createAdminInvitationForEmail(ctx, {
      email: lead.email,
      phone: lead.whatsapp,
      sendEmail: true,
    });

    const newStatus = "acesso_criado";
    if (normalizeLeadStatus(lead.status, lead) !== newStatus) {
      await recordStatusHistory(ctx, args.leadId, lead.status, newStatus);
      await ctx.db.patch(args.leadId, {
        ...buildLeadPatchWithStatus(lead, newStatus),
        accessCreated: true,
      });
      await recomputeLeadDerivedFields(ctx, args.leadId);
    }

    // Registrar no histórico do lead
    await ctx.db.insert("crmNotes", {
      leadId: lead._id,
      content: `E-mail de acesso enviado para ${lead.email}. Status alterado para Acesso criado.`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const generateLeadAccessLink = mutation({
  args: {
    adminPassword: v.string(),
    leadId: v.id("crmLeads"),
  },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);

    const lead = await ctx.db.get(args.leadId);
    if (!lead) throw new Error("Lead não encontrado");
    if (!lead.email) throw new Error("Lead não possui e-mail cadastrado");

    if (await hasAdminUserWithEmail(ctx, lead.email)) {
      throw new Error("Este e-mail já está cadastrado como administrador de um CT.");
    }

    const { token, email } = await createAdminInvitationForEmail(ctx, {
      email: lead.email,
      phone: lead.whatsapp,
      sendEmail: false,
    });

    const newStatus = "acesso_criado";
    if (normalizeLeadStatus(lead.status, lead) !== newStatus) {
      await recordStatusHistory(ctx, args.leadId, lead.status, newStatus);
      await ctx.db.patch(args.leadId, {
        ...buildLeadPatchWithStatus(lead, newStatus),
        accessCreated: true,
      });
      await recomputeLeadDerivedFields(ctx, args.leadId);
    }

    // Registrar no histórico do lead
    await ctx.db.insert("crmNotes", {
      leadId: lead._id,
      content: `Link de acesso gerado para WhatsApp. Status alterado para Acesso criado.`,
      createdAt: Date.now(),
    });

    return { token, email, whatsapp: lead.whatsapp };
  },
});

const RESERVED_SUBDOMAINS = ["www", "admin", "api", "auth", "mail", "blog", "dev", "staging"];

async function isSubdomainAvailable(ctx: DbCtx, subdomain: string): Promise<boolean> {
  const normalized = subdomain.toLowerCase().trim();
  if (RESERVED_SUBDOMAINS.includes(normalized)) return false;
  if (!/^[a-z0-9]{2,}$/.test(normalized)) return false;
  const existing = await ctx.db
    .query("cts")
    .withIndex("by_subdomain", (q) => q.eq("subdomain", normalized))
    .first();
  return !existing;
}

async function generateTestSubdomain(ctx: DbCtx): Promise<string> {
  const base = `cteste${Date.now()}`;
  if (await isSubdomainAvailable(ctx, base)) return base;
  for (let i = 1; i <= 20; i++) {
    const candidate = `${base}${i}`;
    if (await isSubdomainAvailable(ctx, candidate)) return candidate;
  }
  throw new Error("Não foi possível gerar um subdomínio de teste disponível.");
}

export const createTestCtFlow = mutation({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);

    const timestamp = Date.now();
    const email = `cteste+${timestamp}@teste.fightflow.local`;
    const suggestedSubdomain = await generateTestSubdomain(ctx);

    if (await hasAdminUserWithEmail(ctx, email)) {
      throw new Error("E-mail de teste já está em uso. Tente novamente.");
    }

    const normalizedStatus = normalizeLeadStatus("novo");
    const leadId = await ctx.db.insert("crmLeads", {
      name: "CT Teste",
      email,
      modalities: ["MMA"],
      city: "Teste",
      status: normalizedStatus,
      whatsapp: "85999999999",
      instagram: "@cteste",
      subdomain: suggestedSubdomain,
      leadOrigin: "teste_interno",
      nextAction: suggestNextAction(normalizedStatus),
      nextActionDate: timestamp,
      createdAt: timestamp,
      updatedAt: timestamp,
    });

    await recordStatusHistory(ctx, leadId, undefined, normalizedStatus);
    await recomputeLeadDerivedFields(ctx, leadId);

    const token = generateSecureToken();
    const expiresAt = timestamp + 1000 * 60 * 60 * 24;

    await ctx.db.insert("invitations", {
      email,
      phone: "85999999999",
      token,
      role: "admin",
      status: "pending",
      expiresAt,
      createdAt: timestamp,
    });

    const lead = (await ctx.db.get(leadId))!;
    const newStatus = "acesso_criado";
    if (normalizeLeadStatus(lead.status, lead) !== newStatus) {
      await recordStatusHistory(ctx, leadId, lead.status, newStatus);
      await ctx.db.patch(leadId, {
        ...buildLeadPatchWithStatus(lead, newStatus),
        accessCreated: true,
      });
      await recomputeLeadDerivedFields(ctx, leadId);
    }

    await ctx.db.insert("crmNotes", {
      leadId,
      content: `CT de teste criado automaticamente. Subdomínio sugerido: ${suggestedSubdomain}.`,
      createdAt: timestamp,
    });

    return {
      leadId,
      email,
      suggestedSubdomain,
      inviteToken: token,
    };
  },
});

export const listTestCtLeads = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);

    const leads = await ctx.db.query("crmLeads").order("desc").collect();

    const testLeads = leads.filter((l) => l.leadOrigin === "teste_interno");

    const results = [];
    for (const lead of testLeads) {
      let invitation = null;
      if (lead.email) {
        invitation = await findPendingInvitationForEmail(ctx, lead.email);
      }

      const ct = await resolveLeadCt(ctx, lead, invitation);
      const pilot = await getLeadPilot(ctx, lead._id);
      const ctContext = await getLeadCtContext(ctx, lead);

      let onboarding = null;
      if (ct) {
        onboarding = await ctx.db
          .query("ctOnboarding")
          .withIndex("by_ct", (q) => q.eq("ctId", ct._id))
          .unique();
      }

      const pilotJourney = computePilotJourneySteps(lead, {
        pilot,
        ct,
        onboarding,
        ctContext,
      });

      results.push({
        _id: lead._id,
        name: lead.name,
        email: lead.email,
        subdomain: ct?.subdomain ?? lead.subdomain,
        createdAt: lead.createdAt,
        ct: ct ? { _id: ct._id, name: ct.name, subdomain: ct.subdomain } : null,
        invitation: invitation ? { token: invitation.token, status: invitation.status } : null,
        pilotJourney,
        onboardingStatus: onboarding?.status ?? null,
      });
    }

    return results;
  },
});

export const listCities = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);
    return await ctx.db.query("crmCities").order("asc").collect();
  },
});

export const updateCityStatus = mutation({
  args: {
    adminPassword: v.string(),
    id: v.id("crmCities"),
    status: v.union(v.literal("pending"), v.literal("in_progress"), v.literal("completed")),
  },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);
    await ctx.db.patch(args.id, {
      status: args.status,
      updatedAt: Date.now(),
    });
  },
});

export const seedCities = mutation({
  args: { adminPassword: v.string(), cities: v.array(v.string()) },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);
    const existing = await ctx.db.query("crmCities").collect();
    if (existing.length > 0) return;

    for (const cityName of args.cities) {
      await ctx.db.insert("crmCities", {
        name: cityName,
        status: "pending",
        state: "CE",
        updatedAt: Date.now(),
      });
    }
  },
});

const STATUS_OPTIONS_FOR_METRICS = [
  "Não contatado",
  "Contatado",
  "Sem resposta",
  "Em negociação",
  "Piloto",
  "Fechado",
  "Já possui sistema",
  "Sem interesse",
] as const;

const TIMESTAMP_FIELD_NAMES = new Set([
  "createdAt",
  "updatedAt",
  "date",
  "expiresAt",
  "nextStepDate",
  "pilotStartedAt",
  "pilotEndsAt",
  "dismissedAt",
  "completedAt",
  "customDomainPaidAt",
  "stripeAccountCreatedAt",
  "lockUntil",
]);

function toIso(ts: number | undefined): string | null {
  if (ts === undefined) return null;
  return new Date(ts).toISOString();
}

function groupByLeadId<T extends { leadId: Id<"crmLeads"> }>(items: T[]) {
  const map = new Map<Id<"crmLeads">, T[]>();
  for (const item of items) {
    const list = map.get(item.leadId) ?? [];
    list.push(item);
    map.set(item.leadId, list);
  }
  return map;
}

function serializeDoc(doc: Record<string, unknown>, options?: { omit?: string[] }) {
  const omit = new Set(options?.omit ?? ["_creationTime"]);
  const out: Record<string, unknown> = {};
  for (const [key, value] of Object.entries(doc)) {
    if (omit.has(key)) continue;
    if (key === "_id") {
      out.id = value;
      continue;
    }
    if (typeof value === "number" && TIMESTAMP_FIELD_NAMES.has(key)) {
      out[key] = toIso(value);
    } else {
      out[key] = value;
    }
  }
  return out;
}

function sanitizeInvitation(inv: Doc<"invitations">) {
  return {
    email: inv.email,
    phone: inv.phone,
    role: inv.role,
    status: inv.status,
    expiresAt: toIso(inv.expiresAt),
    createdAt: toIso(inv.createdAt),
  };
}

function sanitizeUser(user: Doc<"users">) {
  return {
    email: user.email,
    name: user.name,
    role: user.role,
    isVerified: user.isVerified,
    createdAt: toIso(user.createdAt),
  };
}

function sanitizeCt(ct: Doc<"cts">) {
  return {
    id: ct._id,
    name: ct.name,
    ownerName: ct.ownerName,
    subdomain: ct.subdomain,
    customDomain: ct.customDomain,
    customDomainStatus: ct.customDomainStatus,
    status: ct.status,
    email: ct.email,
    phone: ct.phone,
    address: ct.address,
    pilotEnabled: ct.pilotEnabled,
    pilotStartedAt: toIso(ct.pilotStartedAt),
    pilotEndsAt: toIso(ct.pilotEndsAt),
    locationConfigured: ct.locationConfigured,
  };
}

function sanitizeOnboarding(onboarding: Doc<"ctOnboarding">) {
  return {
    status: onboarding.status,
    currentStepIndex: onboarding.currentStepIndex,
    completedStepIds: onboarding.completedStepIds,
    dismissedAt: toIso(onboarding.dismissedAt),
    completedAt: toIso(onboarding.completedAt),
  };
}

function buildMetricsSummary(leads: Doc<"crmLeads">[]) {
  const counts: Record<string, number> = {};
  for (const status of STATUS_OPTIONS_FOR_METRICS) {
    counts[status] = 0;
  }
  for (const lead of leads) {
    if (lead.status in counts) {
      counts[lead.status]++;
    } else {
      counts[lead.status] = (counts[lead.status] ?? 0) + 1;
    }
  }
  const statusCounts = Object.entries(counts).map(([name, value]) => ({
    name,
    value,
  }));
  return {
    totalLeads: leads.length,
    statusCounts,
    conversionRate: leads.length > 0 ? (counts["Fechado"] / leads.length) * 100 : 0,
  };
}

export const exportCrmFull = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);

    const [
      leads,
      allNotes,
      allHistory,
      allConversations,
      allFeatureRequests,
      allOnboardingBlockers,
      allInvitations,
      allUsers,
      allOnboarding,
    ] = await Promise.all([
      ctx.db.query("crmLeads").order("desc").collect(),
      ctx.db.query("crmNotes").collect(),
      ctx.db.query("crmStatusHistory").collect(),
      ctx.db.query("validationConversations").collect(),
      ctx.db.query("validationFeatureRequests").collect(),
      ctx.db.query("validationOnboardingBlockers").collect(),
      ctx.db.query("invitations").collect(),
      ctx.db.query("users").collect(),
      ctx.db.query("ctOnboarding").collect(),
    ]);

    const notesByLead = groupByLeadId(allNotes);
    const historyByLead = groupByLeadId(allHistory);
    const conversationsByLead = groupByLeadId(allConversations);
    const featureRequestsByLead = groupByLeadId(allFeatureRequests);
    const blockersByLead = groupByLeadId(allOnboardingBlockers);

    const leadEmails = new Set(
      leads.map((l) => l.email?.toLowerCase()).filter(Boolean) as string[],
    );

    const invitationsByEmail = new Map<string, Doc<"invitations">>();
    for (const inv of allInvitations) {
      if (inv.status === "revoked") continue;
      const emailKey = inv.email.toLowerCase();
      if (!leadEmails.has(emailKey)) continue;
      const existing = invitationsByEmail.get(emailKey);
      if (!existing || inv.createdAt > existing.createdAt) {
        invitationsByEmail.set(emailKey, inv);
      }
    }

    const usersByEmail = new Map<string, Doc<"users">>();
    for (const user of allUsers) {
      const emailKey = user.email.toLowerCase();
      if (leadEmails.has(emailKey)) {
        usersByEmail.set(emailKey, user);
      }
    }

    const ctIds = new Set<Id<"cts">>();
    for (const user of usersByEmail.values()) {
      if (user.ctId) ctIds.add(user.ctId);
    }

    const ctsById = new Map<Id<"cts">, Doc<"cts">>();
    for (const ctId of ctIds) {
      const ct = await ctx.db.get(ctId);
      if (ct) ctsById.set(ctId, ct);
    }

    const onboardingByCtId = new Map<Id<"cts">, Doc<"ctOnboarding">>();
    for (const onboarding of allOnboarding) {
      if (ctIds.has(onboarding.ctId)) {
        onboardingByCtId.set(onboarding.ctId, onboarding);
      }
    }

    const exportedLeads = leads.map((lead) => {
      const emailKey = lead.email?.toLowerCase();
      const invitation = emailKey ? (invitationsByEmail.get(emailKey) ?? null) : null;
      const user = emailKey ? (usersByEmail.get(emailKey) ?? null) : null;
      const ct = user?.ctId ? (ctsById.get(user.ctId) ?? null) : null;
      const onboarding = ct ? (onboardingByCtId.get(ct._id) ?? null) : null;

      return {
        ...serializeDoc(lead as unknown as Record<string, unknown>),
        notes: (notesByLead.get(lead._id) ?? [])
          .sort((a, b) => b.createdAt - a.createdAt)
          .map((note) => serializeDoc(note as unknown as Record<string, unknown>)),
        statusHistory: (historyByLead.get(lead._id) ?? [])
          .sort((a, b) => b.createdAt - a.createdAt)
          .map((item) => serializeDoc(item as unknown as Record<string, unknown>)),
        validation: {
          conversations: (conversationsByLead.get(lead._id) ?? [])
            .sort((a, b) => b.date - a.date)
            .map((c) => serializeDoc(c as unknown as Record<string, unknown>)),
          featureRequests: (featureRequestsByLead.get(lead._id) ?? [])
            .sort((a, b) => b.updatedAt - a.updatedAt)
            .map((fr) => serializeDoc(fr as unknown as Record<string, unknown>)),
          onboardingBlockers: (blockersByLead.get(lead._id) ?? []).map((b) =>
            serializeDoc(b as unknown as Record<string, unknown>),
          ),
        },
        pilot: {
          invitation: invitation ? sanitizeInvitation(invitation) : null,
          user: user ? sanitizeUser(user) : null,
          ct: ct ? sanitizeCt(ct) : null,
          onboarding: onboarding ? sanitizeOnboarding(onboarding) : null,
        },
      };
    });

    return {
      meta: {
        exportedAt: new Date().toISOString(),
        version: 1,
        totalLeads: leads.length,
        purpose: "Análise CRM — FightFlow",
      },
      summary: buildMetricsSummary(leads),
      leads: exportedLeads,
    };
  },
});
