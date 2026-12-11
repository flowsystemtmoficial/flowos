// @ts-nocheck
import { v } from "convex/values";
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

type DbCtx = QueryCtx | MutationCtx;

async function checkAdmin(ctx: any, password: string, token?: string) {
  await assertAdminAccess(ctx, password, token);
}

function normalizeLeadEmail(email: string): string {
  return email.toLowerCase().trim();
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
      .withIndex("by_ct_email", (q) =>
        q.eq("ctId", invitation.ctId!).eq("email", normalized),
      )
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

async function hasAdminUserWithEmail(ctx: DbCtx, email: string): Promise<boolean> {
  const normalized = normalizeLeadEmail(email);
  const users = await ctx.db
    .query("users")
    .withIndex("by_email", (q) => q.eq("email", normalized))
    .collect();

  const all =
    users.length > 0
      ? users
      : await ctx.db
          .query("users")
          .withIndex("by_email", (q) => q.eq("email", email))
          .collect();

  return all.some((u) => u.role === "admin");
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
  v.literal("Outros")
);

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

export const getLead = query({
  args: { adminPassword: v.string(), id: v.id("crmLeads") },
  returns: v.union(v.null(), v.any()),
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
      invitation = await ctx.db
        .query("invitations")
        .withIndex("by_email", (q) => q.eq("email", lead.email!))
        .filter((q) => q.neq(q.field("status"), "revoked"))
        .order("desc")
        .first();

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
        "vehicles",
        "clients",
        "ctOnboarding",
        "onboardingEvents",
        "invitations",
        "notifications",
        "editorialPosts",
      ] as const;

      for (const table of tablesWithCTId) {
        try {
          const records = await ctx.db
            .query(table as any)
            .withIndex("by_ct", (q: any) => q.eq("ctId", ct._id))
            .collect();

          for (const record of records) {
            await ctx.db.delete(table, record._id);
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
          await ctx.db.delete("sessions", session._id);
        }
        await ctx.db.delete("users", user._id);
      }

      // Finalmente deletar o CT
      await ctx.db.delete("cts", ct._id);
    }

    // 3. Revogar convites pelo e-mail do lead (mesmo que não vinculados ao CT ainda)
    if (lead.email) {
      const pendingInvites = await ctx.db
        .query("invitations")
        .withIndex("by_email", (q) => q.eq("email", lead.email!))
        .filter((q) => q.eq(q.field("status"), "pending"))
        .collect();

      for (const invite of pendingInvites) {
        await ctx.db.patch(invite._id, { status: "revoked" });
      }
    }

    // 4. Resetar flags do Lead
    await ctx.db.patch(args.leadId, {
      accessCreated: false,
      linkSentToStudents: false,
      studentsRegistered: false,
      realPixHappened: false,
      subdomain: undefined,
      updatedAt: Date.now(),
    });

    // 5. Registrar no histórico
    await ctx.db.insert("crmNotes", {
      leadId: args.leadId,
      content:
        "Reset total realizado: CT, Usuários e dados apagados. O lead pode recomeçar do zero.",
      createdAt: Date.now(),
    });

    await recomputeLeadDerivedFields(ctx, args.leadId);

    return { success: true };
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

    // Criar convite
    const token = generateSecureToken();
    const expiresAt = Date.now() + 1000 * 60 * 60 * 24; // 24 hours

    // Revogar convites anteriores pendentes para este e-mail
    const existingInvitations = await ctx.db
      .query("invitations")
      .withIndex("by_email", (q) => q.eq("email", lead.email!))
      .filter((q) => q.eq(q.field("status"), "pending"))
      .collect();

    for (const invite of existingInvitations) {
      await ctx.db.patch(invite._id, { status: "revoked" });
    }

    await ctx.db.insert("invitations", {
      email: lead.email,
      token,
      role: "admin", // Leads são prospectos de donos de CT
      status: "pending",
      expiresAt,
      createdAt: Date.now(),
    });

    // Agendar envio do e-mail
    await ctx.scheduler.runAfter(0, internal.invitations.sendInviteAction, {
      email: lead.email,
      token: token,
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

    // Criar convite
    const token = generateSecureToken();
    const expiresAt = Date.now() + 1000 * 60 * 60 * 24; // 24 hours

    // Revogar convites anteriores pendentes para este e-mail
    const existingInvitations = await ctx.db
      .query("invitations")
      .withIndex("by_email", (q) => q.eq("email", lead.email!))
      .filter((q) => q.eq(q.field("status"), "pending"))
      .collect();

    for (const invite of existingInvitations) {
      await ctx.db.patch(invite._id, { status: "revoked" });
    }

    await ctx.db.insert("invitations", {
      email: lead.email,
      phone: lead.whatsapp,
      token,
      role: "admin",
      status: "pending",
      expiresAt,
      createdAt: Date.now(),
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

    return { token, email: lead.email, whatsapp: lead.whatsapp };
  },
});

const RESERVED_SUBDOMAINS = ["www", "admin", "api", "auth", "mail", "blog", "dev", "staging"];

async function isSubdomainAvailable(
  ctx: DbCtx,
  subdomain: string,
): Promise<boolean> {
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
  returns: v.array(v.any()),
  handler: async (ctx, args) => {
    await checkAdmin(ctx, args.adminPassword);

    const leads = await ctx.db
      .query("crmLeads")
      .order("desc")
      .collect();

    const testLeads = leads.filter((l) => l.leadOrigin === "teste_interno");

    const results: Array<Record<string, unknown>> = [];
    for (const lead of testLeads) {
      let invitation = null;
      if (lead.email) {
        invitation = await ctx.db
          .query("invitations")
          .withIndex("by_email", (q) => q.eq("email", lead.email!))
          .filter((q) => q.neq(q.field("status"), "revoked"))
          .order("desc")
          .first();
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
        ct: ct
          ? { _id: ct._id, name: ct.name, subdomain: ct.subdomain }
          : null,
        invitation: invitation
          ? { token: invitation.token, status: invitation.status }
          : null,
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
