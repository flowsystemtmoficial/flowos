import { v } from "convex/values";
import { internalMutation, internalQuery } from "./_generated/server";
import type { Doc, Id } from "./_generated/dataModel";
import type { MutationCtx, QueryCtx } from "./_generated/server";
import {
  buildLeadPatchWithStatus,
  recordStatusHistory,
  recomputeLeadDerivedFields,
  resolveLeadCt,
  syncLeadFieldsFromCt,
  syncLeadJourneyFromSources,
} from "./lib/crmLeadDb";
import { normalizeLeadStatus } from "./lib/crmLeadLogic";
import {
  createAdminInvitationForEmail,
  hasAdminUserWithEmail,
  normalizeLeadEmail,
} from "./lib/invitationHelpers";
import { hasMemberRole } from "./lib/memberTypes";

const MAX_ROSTER_ITEMS = 100;

export const hubIdentityValidator = v.object({
  fightflowLeadId: v.optional(v.string()),
  subdomain: v.optional(v.string()),
  email: v.optional(v.string()),
});

export const ctModuleValidator = v.union(
  v.literal("site"),
  v.literal("store"),
  v.literal("events"),
  v.literal("facial"),
  v.literal("sponsors"),
  v.literal("brandedLauncher"),
);

export const ctOpsSnapshotValidator = v.object({
  linked: v.boolean(),
  fightflowLeadId: v.union(v.string(), v.null()),
  ct: v.union(
    v.object({
      ctId: v.string(),
      name: v.string(),
      subdomain: v.union(v.string(), v.null()),
      siteEnabled: v.boolean(),
      storeEnabled: v.boolean(),
      eventsEnabled: v.boolean(),
      facialAttendanceEnabled: v.boolean(),
      sponsorsEnabled: v.boolean(),
      brandedLauncher: v.boolean(),
    }),
    v.null(),
  ),
});

export const rosterMemberValidator = v.object({
  externalId: v.string(),
  name: v.string(),
  email: v.union(v.string(), v.null()),
  phone: v.union(v.string(), v.null()),
  status: v.union(v.string(), v.null()),
});

export const ctRosterValidator = v.object({
  linked: v.boolean(),
  ctName: v.union(v.string(), v.null()),
  subdomain: v.union(v.string(), v.null()),
  studentCount: v.number(),
  instructorCount: v.number(),
  students: v.array(rosterMemberValidator),
  instructors: v.array(rosterMemberValidator),
});

type HubIdentity = {
  fightflowLeadId?: string;
  subdomain?: string;
  email?: string;
};

type CtModule = "site" | "store" | "events" | "facial" | "sponsors" | "brandedLauncher";

type DbCtx = QueryCtx | MutationCtx;

function ctToSnapshot(ct: Doc<"cts">) {
  return {
    ctId: ct._id,
    name: ct.name,
    subdomain: ct.subdomain ?? null,
    siteEnabled: ct.siteEnabled === true,
    storeEnabled: ct.storeEnabled ?? false,
    eventsEnabled: ct.eventsEnabled !== false,
    facialAttendanceEnabled: ct.facialAttendanceEnabled ?? false,
    sponsorsEnabled: ct.sponsorsEnabled !== false,
    brandedLauncher: ct.brandedLauncher ?? false,
  };
}

async function findFightflowLeadByEmail(
  ctx: DbCtx,
  email: string,
): Promise<Doc<"crmLeads"> | null> {
  const normalized = normalizeLeadEmail(email);
  const leads = await ctx.db
    .query("crmLeads")
    .withIndex("by_email", (q) => q.eq("email", normalized))
    .collect();

  if (leads.length > 0) {
    return leads.sort((a, b) => b.updatedAt - a.updatedAt)[0] ?? null;
  }

  const legacy = await ctx.db
    .query("crmLeads")
    .withIndex("by_email", (q) => q.eq("email", email.trim()))
    .collect();

  if (legacy.length > 0) {
    return legacy.sort((a, b) => b.updatedAt - a.updatedAt)[0] ?? null;
  }

  return null;
}

async function resolveFightflowLead(
  ctx: DbCtx,
  identity: HubIdentity,
): Promise<Doc<"crmLeads"> | null> {
  if (identity.fightflowLeadId?.trim()) {
    const lead = await ctx.db.get("crmLeads", identity.fightflowLeadId.trim() as Id<"crmLeads">);
    if (lead) return lead;
  }

  if (identity.email?.trim()) {
    return await findFightflowLeadByEmail(ctx, identity.email);
  }

  return null;
}

async function resolveCtForHub(
  ctx: DbCtx,
  identity: HubIdentity,
): Promise<{ ct: Doc<"cts"> | null; lead: Doc<"crmLeads"> | null }> {
  const lead = await resolveFightflowLead(ctx, identity);

  if (lead) {
    const ct = await resolveLeadCt(ctx, lead);
    if (ct) return { ct, lead };
  }

  if (identity.subdomain?.trim()) {
    const normalized = identity.subdomain.toLowerCase().trim();
    const ct = await ctx.db
      .query("cts")
      .withIndex("by_subdomain", (q) => q.eq("subdomain", normalized))
      .first();
    if (ct) return { ct, lead };
  }

  if (identity.email?.trim()) {
    const syntheticLead = { email: identity.email.trim() } as Doc<"crmLeads">;
    const ct = await resolveLeadCt(ctx, syntheticLead);
    if (ct) return { ct, lead };
  }

  return { ct: null, lead };
}

function requireIdentity(identity: HubIdentity): void {
  const hasId = !!identity.fightflowLeadId?.trim();
  const hasSubdomain = !!identity.subdomain?.trim();
  const hasEmail = !!identity.email?.trim();
  if (!hasId && !hasSubdomain && !hasEmail) {
    throw new Error("Informe fightflowLeadId, subdomain ou email.");
  }
}

export const getCtOpsSnapshot = internalQuery({
  args: { identity: hubIdentityValidator },
  returns: ctOpsSnapshotValidator,
  handler: async (ctx, args) => {
    requireIdentity(args.identity);
    const { ct, lead } = await resolveCtForHub(ctx, args.identity);

    return {
      linked: ct !== null,
      fightflowLeadId: lead?._id ?? args.identity.fightflowLeadId?.trim() ?? null,
      ct: ct ? ctToSnapshot(ct) : null,
    };
  },
});

function memberToRosterEntry(member: Doc<"members">) {
  const status = hasMemberRole(member.roles, "instructor")
    ? (member.instructorStatus ?? null)
    : hasMemberRole(member.roles, "student")
      ? (member.studentStatus ?? null)
      : null;

  return {
    externalId: member._id,
    name: member.name,
    email: member.email ?? null,
    phone: member.phone ?? null,
    status,
  };
}

export const getCtRoster = internalQuery({
  args: { identity: hubIdentityValidator },
  returns: ctRosterValidator,
  handler: async (ctx, args) => {
    requireIdentity(args.identity);
    const { ct } = await resolveCtForHub(ctx, args.identity);

    if (!ct) {
      return {
        linked: false,
        ctName: null,
        subdomain: null,
        studentCount: 0,
        instructorCount: 0,
        students: [],
        instructors: [],
      };
    }

    const members = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", ct._id))
      .collect();

    const students = members
      .filter((member) => hasMemberRole(member.roles, "student"))
      .sort((a, b) => a.name.localeCompare(b.name, "pt-BR"))
      .map(memberToRosterEntry);

    const instructors = members
      .filter((member) => hasMemberRole(member.roles, "instructor"))
      .sort((a, b) => a.name.localeCompare(b.name, "pt-BR"))
      .map(memberToRosterEntry);

    return {
      linked: true,
      ctName: ct.name,
      subdomain: ct.subdomain ?? null,
      studentCount: students.length,
      instructorCount: instructors.length,
      students: students.slice(0, MAX_ROSTER_ITEMS),
      instructors: instructors.slice(0, MAX_ROSTER_ITEMS),
    };
  },
});

async function applyCtModule(
  ctx: MutationCtx,
  ctId: Id<"cts">,
  module: CtModule,
  enabled: boolean,
): Promise<void> {
  const now = Date.now();

  switch (module) {
    case "site":
      await ctx.db.patch(ctId, { siteEnabled: enabled });
      await ctx.db.insert("auditLogs", {
        action: "site_module_toggled",
        details: `Módulo de site ${enabled ? "ativado" : "desativado"} via Hub.`,
        createdAt: now,
      });
      break;
    case "store":
      await ctx.db.patch(ctId, { storeEnabled: enabled });
      await ctx.db.insert("auditLogs", {
        action: "store_module_toggled",
        details: `Módulo de loja ${enabled ? "ativado" : "desativado"} via Hub.`,
        createdAt: now,
      });
      break;
    case "events":
      await ctx.db.patch(ctId, { eventsEnabled: enabled });
      await ctx.db.insert("auditLogs", {
        action: "events_module_toggled",
        details: `Módulo de eventos ${enabled ? "ativado" : "desativado"} via Hub.`,
        createdAt: now,
      });
      break;
    case "facial":
      await ctx.db.patch(ctId, { facialAttendanceEnabled: enabled });
      await ctx.db.insert("auditLogs", {
        action: "facial_attendance_toggled",
        details: `Presença facial ${enabled ? "ativada" : "desativada"} via Hub.`,
        createdAt: now,
      });
      break;
    case "sponsors":
      await ctx.db.patch(ctId, { sponsorsEnabled: enabled });
      await ctx.db.insert("auditLogs", {
        action: "sponsors_module_toggled",
        details: `Módulo de patrocinadores ${enabled ? "ativado" : "desativado"} via Hub.`,
        createdAt: now,
      });
      break;
    case "brandedLauncher":
      await ctx.db.patch(ctId, { brandedLauncher: enabled });
      await ctx.db.insert("auditLogs", {
        action: "branded_launcher_toggled",
        details: `App na gaveta ${enabled ? "ativado" : "desativado"} via Hub.`,
        createdAt: now,
      });
      break;
    default:
      throw new Error("Módulo inválido.");
  }
}

export const setCtModule = internalMutation({
  args: {
    identity: hubIdentityValidator,
    module: ctModuleValidator,
    enabled: v.boolean(),
  },
  returns: ctOpsSnapshotValidator,
  handler: async (ctx, args) => {
    requireIdentity(args.identity);
    const { ct } = await resolveCtForHub(ctx, args.identity);
    if (!ct) {
      throw new Error("Nenhum CT vinculado. Vincule pelo subdomínio ou sincronize o lead.");
    }

    await applyCtModule(ctx, ct._id, args.module, args.enabled);
    const updated = await ctx.db.get("cts", ct._id);
    if (!updated) throw new Error("CT não encontrado após atualização.");

    const lead = await resolveFightflowLead(ctx, args.identity);
    return {
      linked: true,
      fightflowLeadId: lead?._id ?? args.identity.fightflowLeadId?.trim() ?? null,
      ct: ctToSnapshot(updated),
    };
  },
});

async function sendAccessForEmail(
  ctx: MutationCtx,
  email: string,
  phone: string | undefined,
  lead: Doc<"crmLeads"> | null,
): Promise<{ success: boolean; firstAccessUrl?: string }> {
  const normalizedEmail = normalizeLeadEmail(email);
  if (!normalizedEmail) {
    throw new Error("E-mail inválido.");
  }

  if (await hasAdminUserWithEmail(ctx, normalizedEmail)) {
    throw new Error("Este e-mail já está cadastrado como administrador de um CT.");
  }

  const { firstAccessUrl } = await createAdminInvitationForEmail(ctx, {
    email: normalizedEmail,
    phone,
    sendEmail: true,
  });

  if (lead) {
    const newStatus = "acesso_criado";
    if (normalizeLeadStatus(lead.status, lead) !== newStatus) {
      await recordStatusHistory(ctx, lead._id, lead.status, newStatus);
      await ctx.db.patch(lead._id, {
        ...buildLeadPatchWithStatus(lead, newStatus),
        accessCreated: true,
      });
      await recomputeLeadDerivedFields(ctx, lead._id);
    }

    await ctx.db.insert("crmNotes", {
      leadId: lead._id,
      content: `E-mail de acesso enviado via Hub para ${normalizedEmail}.`,
      createdAt: Date.now(),
    });
  }

  await ctx.db.insert("auditLogs", {
    action: "hub_access_email",
    details: `Convite enviado via Hub para ${normalizedEmail}.`,
    createdAt: Date.now(),
  });

  return { success: true, firstAccessUrl };
}

async function generateAccessForEmail(
  ctx: MutationCtx,
  email: string,
  phone: string | undefined,
  lead: Doc<"crmLeads"> | null,
): Promise<{ firstAccessUrl: string; email: string }> {
  const normalizedEmail = normalizeLeadEmail(email);
  if (!normalizedEmail) {
    throw new Error("E-mail inválido.");
  }

  if (await hasAdminUserWithEmail(ctx, normalizedEmail)) {
    throw new Error("Este e-mail já está cadastrado como administrador de um CT.");
  }

  const { firstAccessUrl, email: inviteEmail } = await createAdminInvitationForEmail(ctx, {
    email: normalizedEmail,
    phone,
    sendEmail: false,
  });

  if (lead) {
    const newStatus = "acesso_criado";
    if (normalizeLeadStatus(lead.status, lead) !== newStatus) {
      await recordStatusHistory(ctx, lead._id, lead.status, newStatus);
      await ctx.db.patch(lead._id, {
        ...buildLeadPatchWithStatus(lead, newStatus),
        accessCreated: true,
      });
      await recomputeLeadDerivedFields(ctx, lead._id);
    }

    await ctx.db.insert("crmNotes", {
      leadId: lead._id,
      content: "Link de acesso gerado via Hub.",
      createdAt: Date.now(),
    });
  }

  await ctx.db.insert("auditLogs", {
    action: "hub_access_link",
    details: `Link de acesso gerado via Hub para ${normalizedEmail}.`,
    createdAt: Date.now(),
  });

  return { firstAccessUrl, email: inviteEmail };
}

export const sendAccessEmail = internalMutation({
  args: {
    identity: hubIdentityValidator,
    whatsapp: v.optional(v.string()),
  },
  returns: v.object({
    success: v.boolean(),
    firstAccessUrl: v.optional(v.string()),
  }),
  handler: async (ctx, args) => {
    const email = args.identity.email?.trim();
    if (!email) {
      throw new Error("E-mail obrigatório para enviar convite.");
    }

    const lead = await resolveFightflowLead(ctx, args.identity);
    return await sendAccessForEmail(ctx, email, args.whatsapp?.trim(), lead);
  },
});

export const generateAccessLink = internalMutation({
  args: {
    identity: hubIdentityValidator,
    whatsapp: v.optional(v.string()),
  },
  returns: v.object({
    firstAccessUrl: v.string(),
    email: v.string(),
  }),
  handler: async (ctx, args) => {
    const email = args.identity.email?.trim();
    if (!email) {
      throw new Error("E-mail obrigatório para gerar link.");
    }

    const lead = await resolveFightflowLead(ctx, args.identity);
    return await generateAccessForEmail(ctx, email, args.whatsapp?.trim(), lead);
  },
});

export const linkLeadToCt = internalMutation({
  args: {
    identity: hubIdentityValidator,
    subdomain: v.string(),
  },
  returns: v.object({
    ctId: v.string(),
    ctName: v.string(),
    subdomain: v.union(v.string(), v.null()),
    snapshot: ctOpsSnapshotValidator,
  }),
  handler: async (ctx, args) => {
    const lead = await resolveFightflowLead(ctx, args.identity);
    if (!lead) {
      throw new Error(
        "Lead não encontrado no Fightflow. Sincronize o lead ou use um fightflowLeadId válido.",
      );
    }

    const normalized = args.subdomain.toLowerCase().trim();
    if (!normalized) {
      throw new Error("Informe um subdomínio válido.");
    }

    const ct = await ctx.db
      .query("cts")
      .withIndex("by_subdomain", (q) => q.eq("subdomain", normalized))
      .first();

    if (!ct) {
      throw new Error(`Nenhum CT encontrado com subdomínio "${normalized}".`);
    }

    await ctx.db.patch(lead._id, {
      subdomain: normalized,
      updatedAt: Date.now(),
    });
    await syncLeadFieldsFromCt(ctx, lead._id, ct);
    await syncLeadJourneyFromSources(ctx, lead._id);
    await recomputeLeadDerivedFields(ctx, lead._id);

    const updatedCt = await ctx.db.get("cts", ct._id);
    if (!updatedCt) throw new Error("CT não encontrado.");

    return {
      ctId: ct._id,
      ctName: ct.name,
      subdomain: ct.subdomain ?? null,
      snapshot: {
        linked: true,
        fightflowLeadId: lead._id,
        ct: ctToSnapshot(updatedCt),
      },
    };
  },
});

export const syncLeadCtLink = internalMutation({
  args: { identity: hubIdentityValidator },
  returns: v.object({
    linked: v.boolean(),
    ctId: v.optional(v.string()),
    ctName: v.optional(v.string()),
    subdomain: v.optional(v.string()),
    snapshot: ctOpsSnapshotValidator,
  }),
  handler: async (ctx, args) => {
    const lead = await resolveFightflowLead(ctx, args.identity);
    if (!lead) {
      return {
        linked: false,
        snapshot: {
          linked: false,
          fightflowLeadId: args.identity.fightflowLeadId?.trim() ?? null,
          ct: null,
        },
      };
    }

    const ct = await resolveLeadCt(ctx, lead);
    if (!ct) {
      return {
        linked: false,
        snapshot: {
          linked: false,
          fightflowLeadId: lead._id,
          ct: null,
        },
      };
    }

    await syncLeadFieldsFromCt(ctx, lead._id, ct);
    await syncLeadJourneyFromSources(ctx, lead._id);
    await recomputeLeadDerivedFields(ctx, lead._id);

    const updatedCt = await ctx.db.get("cts", ct._id);
    if (!updatedCt) throw new Error("CT não encontrado.");

    return {
      linked: true,
      ctId: ct._id,
      ctName: ct.name,
      subdomain: ct.subdomain ?? undefined,
      snapshot: {
        linked: true,
        fightflowLeadId: lead._id,
        ct: ctToSnapshot(updatedCt),
      },
    };
  },
});

export const getPlatformAuditLogs = internalQuery({
  args: { limit: v.number() },
  handler: async (ctx, args) => {
    const logs = await ctx.db
      .query("auditLogs")
      .withIndex("by_created_at")
      .order("desc")
      .take(args.limit);

    const result = [];
    for (const log of logs) {
      let userName = "Sistema / Hub";
      let userEmail = "";
      let ctName = "";
      let subdomain = "";

      if (log.userId) {
        const user = await ctx.db.get(log.userId);
        if (user) {
          userName = user.name;
          userEmail = user.email;
          if (user.ctId) {
            const ct = await ctx.db.get(user.ctId);
            if (ct) {
              ctName = ct.name;
              subdomain = ct.subdomain ?? "";
            }
          }
        }
      }

      result.push({
        _id: log._id,
        action: log.action,
        details: log.details,
        userName,
        userEmail,
        ctName,
        subdomain,
        createdAt: log.createdAt,
      });
    }

    return result;
  },
});

export const getPlatformErrorLogs = internalQuery({
  args: { limit: v.number() },
  handler: async (ctx, args) => {
    const result: Array<{
      _id: string;
      kind: string;
      severity: "error" | "warning";
      summary: string;
      details: string;
      ctName: string;
      subdomain: string;
      recipient: string;
      createdAt: number;
    }> = [];

    // ── 1. E-mails com falha ──────────────────────────────────────────────
    const failedEmails = await ctx.db
      .query("emailLogs")
      .withIndex("by_status", (q) => q.eq("status", "failed"))
      .order("desc")
      .take(Math.floor(args.limit / 2));

    for (const el of failedEmails) {
      result.push({
        _id: el._id,
        kind: "email_failed",
        severity: "error",
        summary: `Falha no envio de e-mail`,
        details: `Para: ${el.to} | Assunto: ${el.subject}${el.error ? ` | Erro: ${el.error}` : ""}`,
        ctName: "",
        subdomain: "",
        recipient: el.to,
        createdAt: el.createdAt,
      });
    }

    // ── 2. Últimas X entradas do billingReminderLogs (WhatsApp / notificações) ─
    // Não há status "failed" nessa tabela, mas podemos mostrar os recentes como
    // atividade de automação (warning, pois pode ter chegado ou não).
    const recentBilling = await ctx.db
      .query("billingReminderLogs")
      .withIndex("by_ct_created")
      .order("desc")
      .take(Math.floor(args.limit / 2));

    for (const bl of recentBilling) {
      const ct = await ctx.db.get(bl.ctId);
      const kindLabel =
        bl.kind === "student_late"
          ? "Cobrança - Atrasado"
          : bl.kind === "student_pending"
          ? "Cobrança - Pendente"
          : "Resumo Diário";

      result.push({
        _id: bl._id,
        kind: `billing_reminder_${bl.kind}`,
        severity: "warning",
        summary: `Notificação: ${kindLabel}`,
        details: `Aluno: ${bl.studentName ?? "–"} | Telefone: ${bl.phone ?? "–"} | Data: ${bl.sentDate} | WhatsApp: ${bl.whatsappSent ? "Sim" : "Não"}`,
        ctName: ct?.name ?? "",
        subdomain: ct?.subdomain ?? "",
        recipient: bl.phone ?? "",
        createdAt: bl.createdAt,
      });
    }

    // Ordena por data desc e aplica limit
    result.sort((a, b) => b.createdAt - a.createdAt);
    return result.slice(0, args.limit);
  },
});
