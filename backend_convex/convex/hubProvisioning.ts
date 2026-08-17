import { v } from "convex/values";
import { internalMutation } from "./_generated/server";
import {
  createAdminInvitationForEmail,
  hasAdminUserWithEmail,
  normalizeLeadEmail,
} from "./lib/invitationHelpers";

export const provisionFromHub = internalMutation({
  args: {
    name: v.string(),
    email: v.string(),
    whatsapp: v.optional(v.string()),
    company: v.optional(v.string()),
    hubLeadId: v.optional(v.string()),
  },
  returns: v.object({
    firstAccessUrl: v.string(),
    email: v.string(),
  }),
  handler: async (ctx, args) => {
    const email = normalizeLeadEmail(args.email);
    if (!email) {
      throw new Error("E-mail inválido.");
    }

    if (await hasAdminUserWithEmail(ctx, email)) {
      throw new Error("Este e-mail já está cadastrado como administrador de um CT.");
    }

    const { firstAccessUrl } = await createAdminInvitationForEmail(ctx, {
      email,
      phone: args.whatsapp?.trim() || undefined,
      sendEmail: true,
    });

    const hubRef = args.hubLeadId ? ` (hubLeadId: ${args.hubLeadId})` : "";
    const companyRef = args.company?.trim() ? ` — ${args.company.trim()}` : "";
    await ctx.db.insert("auditLogs", {
      action: "hub_provision",
      details: `Convite criado via Hub para ${email}${args.name ? ` — ${args.name}` : ""}${companyRef}${hubRef}`,
      createdAt: Date.now(),
    });

    return { firstAccessUrl, email };
  },
});
