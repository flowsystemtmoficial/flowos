import { v } from "convex/values";
import { mutation, query } from "./_generated/server";
import { getAuthAdminCTId } from "./utils";
import {
  hasDynamicPixConfig,
  pickStaticPixFromCt,
  staticPixFieldsValidator,
  trimStaticPixFields,
} from "./lib/staticPix";

const monthlyPlanPixValidator = v.object({
  _id: v.id("plans"),
  name: v.string(),
  amount: v.number(),
  pixCopiaECola: v.optional(v.string()),
});

const bankPixSettingsReturnValidator = v.object({
  pixCopiaECola: v.optional(v.string()),
  pixKey: v.optional(v.string()),
  pixRecipientName: v.optional(v.string()),
  pixRecipientCpf: v.optional(v.string()),
  pixBank: v.optional(v.string()),
  pixIdentifier: v.optional(v.string()),
  pixCity: v.optional(v.string()),
  hasDynamicPix: v.boolean(),
  monthlyPlans: v.array(monthlyPlanPixValidator),
});

function trimCopia(value?: string): string | undefined {
  const t = value?.trim();
  return t ? t : undefined;
}

export const getCtPixSettings = query({
  args: { token: v.string() },
  returns: bankPixSettingsReturnValidator,
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const ct = await ctx.db.get(ctId);
    if (!ct) {
      throw new Error("CT não encontrado.");
    }

    const plans = await ctx.db
      .query("plans")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .filter((q) => q.eq(q.field("active"), true))
      .collect();

    const monthlyPlans = plans
      .filter((p) => p.type !== "daily")
      .sort((a, b) => (a.order ?? 0) - (b.order ?? 0))
      .map((plan) => ({
        _id: plan._id,
        name: plan.name,
        amount: plan.amount,
        pixCopiaECola: trimCopia(plan.pixCopiaECola),
      }));

    return {
      ...pickStaticPixFromCt(ct),
      hasDynamicPix: hasDynamicPixConfig(ct),
      monthlyPlans,
    };
  },
});

export const updateCtPixSettings = mutation({
  args: {
    token: v.string(),
    ...staticPixFieldsValidator,
  },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const { token: _token, ...pixFields } = args;
    const trimmed = trimStaticPixFields(pixFields);

    await ctx.db.patch(ctId, trimmed);

    await ctx.db.insert("auditLogs", {
      action: "ct_pix_settings_updated",
      details: "Configurações Pix do CT atualizadas pelo admin.",
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const saveBankPixSettings = mutation({
  args: {
    token: v.string(),
    pixCopiaECola: v.optional(v.string()),
    pixKey: v.optional(v.string()),
    pixRecipientName: v.optional(v.string()),
    pixRecipientCpf: v.optional(v.string()),
    pixBank: v.optional(v.string()),
    pixIdentifier: v.optional(v.string()),
    pixCity: v.optional(v.string()),
    planPixCodes: v.array(
      v.object({
        planId: v.id("plans"),
        pixCopiaECola: v.optional(v.string()),
      }),
    ),
  },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const { token: _token, planPixCodes, ...ctFields } = args;

    const trimmedCt = trimStaticPixFields(ctFields);
    await ctx.db.patch(ctId, trimmedCt);

    for (const entry of planPixCodes) {
      const plan = await ctx.db.get(entry.planId);
      if (!plan || plan.ctId !== ctId) {
        throw new Error(`Plano não encontrado: ${entry.planId}`);
      }
      if (plan.type === "daily") {
        throw new Error("Pix por plano aplica-se apenas a planos mensais.");
      }

      const copia = trimCopia(entry.pixCopiaECola);
      await ctx.db.patch(entry.planId, {
        pixCopiaECola: copia,
        pixKey: undefined,
        pixRecipientName: undefined,
        pixRecipientCpf: undefined,
        pixBank: undefined,
        pixIdentifier: undefined,
      });
    }

    await ctx.db.insert("auditLogs", {
      action: "bank_pix_settings_saved",
      details: `Pix do banco atualizado (${planPixCodes.length} plano(s) mensais).`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});
