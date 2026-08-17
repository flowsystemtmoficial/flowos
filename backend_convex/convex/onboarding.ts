// @ts-nocheck
import { v } from "convex/values";
import { mutation, query } from "./_generated/server";
import { getUserId, validateCTAccess } from "./utils";
import type { Doc, Id } from "./_generated/dataModel";

export const ONBOARDING_STEP_IDS = [
  "welcome",
  "notifications",
  "modules",
  "plan",
  "modalidades",
  "turma",
  "settings",
  "share",
] as const;

/** Índice do passo turma antes de inserir modalidades (plan=2, turma=3). */
const LEGACY_TURMA_STEP_INDEX = 3;

export type OnboardingStepId = (typeof ONBOARDING_STEP_IDS)[number];

const notificationPrefsValidator = v.object({
  emailAlerts: v.boolean(),
  whatsappOperational: v.boolean(),
  billingReminders: v.boolean(),
  newStudentSignup: v.boolean(),
  newStoreOrders: v.optional(v.boolean()),
  weeklySummary: v.boolean(),
});

function mergeUnique(existing: string[], incoming: string[]): string[] {
  const valid = new Set<string>(ONBOARDING_STEP_IDS);
  const set = new Set([...existing, ...incoming].filter((id) => valid.has(id)));
  return ONBOARDING_STEP_IDS.filter((id) => set.has(id));
}

function inferCompletedStepsFromCt(
  ct: Doc<"cts"> | null,
  plansCount: number,
  categoriesCount: number,
): OnboardingStepId[] {
  const done: OnboardingStepId[] = [];

  if (plansCount > 0) done.push("plan");
  if ((ct?.modalities?.length ?? 0) > 0) done.push("modalidades");
  if (categoriesCount > 0) done.push("turma");

  if (ct?.name?.trim() && ct?.phone?.trim() && typeof ct?.foundedYear === "number") {
    done.push("settings");
  }

  return done;
}

/** Desloca currentStepIndex quando o passo modalidades foi inserido antes de turma. */
function migrateStepIndexForModalidadesStep(row: Doc<"ctOnboarding">): number | undefined {
  // Desativando migração automática que estava causando pulo de etapas
  // para novos usuários. O Onboarding agora segue o fluxo linear.
  return undefined;
}

/** Ajusta índice após remoção do passo mercadopago (antigo índice 5). */
function migrateStepIndexAfterMercadoPagoRemoval(row: Doc<"ctOnboarding">): number | undefined {
  if (row.currentStepIndex > 5) {
    return row.currentStepIndex - 1;
  }
  return undefined;
}

/** Ajusta índice após remoção do passo landing (share era índice 7, passou a 6). */
function migrateStepIndexAfterLandingRemoval(row: Doc<"ctOnboarding">): number | undefined {
  if (row.currentStepIndex >= 7) {
    return row.currentStepIndex - 1;
  }
  return undefined;
}

/** Ajusta índice após inserção do passo modules (índice 2). */
function migrateStepIndexAfterModulesInsertion(row: Doc<"ctOnboarding">): number | undefined {
  if (row.completedStepIds.includes("modules")) return undefined;
  if (row.currentStepIndex > 2) return row.currentStepIndex + 1;
  return undefined;
}

function resolveMigratedStepIndex(row: Doc<"ctOnboarding">): number | undefined {
  const mpIdx = migrateStepIndexAfterMercadoPagoRemoval(row);
  const baseRow = mpIdx !== undefined ? { ...row, currentStepIndex: mpIdx } : row;
  const landingIdx = migrateStepIndexAfterLandingRemoval(baseRow);
  const landingRow =
    landingIdx !== undefined ? { ...baseRow, currentStepIndex: landingIdx } : baseRow;
  const modulesIdx = migrateStepIndexAfterModulesInsertion(landingRow);
  return modulesIdx ?? landingIdx ?? mpIdx;
}

async function applyModalidadesStepMigrationIfNeeded(
  ctx: { db: { patch: (id: Id<"ctOnboarding">, patch: object) => Promise<void> } },
  row: Doc<"ctOnboarding">,
): Promise<Doc<"ctOnboarding">> {
  const nextIndex = migrateStepIndexForModalidadesStep(row);
  if (nextIndex === undefined || nextIndex === row.currentStepIndex) {
    return row;
  }
  await ctx.db.patch(row._id, {
    currentStepIndex: nextIndex,
    updatedAt: Date.now(),
  });
  return { ...row, currentStepIndex: nextIndex };
}

function onboardingBannerVisible(row: Doc<"ctOnboarding"> | null | undefined): boolean {
  if (!row) return true;
  if (row.status === "completed" || row.status === "dismissed") return false;
  return row.status === "in_progress";
}

async function insertEvent(
  ctx: any,
  args: {
    ctId: Id<"cts">;
    userId: Id<"users">;
    event: Doc<"onboardingEvents">["event"];
    stepId?: string;
    metadata?: string;
  },
) {
  await ctx.db.insert("onboardingEvents", {
    ctId: args.ctId,
    userId: args.userId,
    event: args.event,
    stepId: args.stepId,
    metadata: args.metadata,
    createdAt: Date.now(),
  });
}

export const getDashboard = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return null;

    let user;
    try {
      user = await getUserId(ctx, args.token);
    } catch {
      return null;
    }

    if (user.role !== "admin" || !user.ctId) return null;

    const ct = await ctx.db.get(user.ctId);
    const row = await ctx.db
      .query("ctOnboarding")
      .withIndex("by_ct", (q) => q.eq("ctId", user.ctId!))
      .unique();

    let plansCount = 0;
    let categoriesCount = 0;
    if (row?.status === "in_progress") {
      plansCount = (
        await ctx.db
          .query("plans")
          .withIndex("by_ct_active", (q) => q.eq("ctId", user.ctId!).eq("active", true))
          .collect()
      ).length;

      categoriesCount = (
        await ctx.db
          .query("categories")
          .withIndex("by_ct_active", (q) => q.eq("ctId", user.ctId!).eq("active", true))
          .collect()
      ).length;
    }

    const inferred = inferCompletedStepsFromCt(ct, plansCount, categoriesCount);
    const cleanedCompleted = mergeUnique(row?.completedStepIds ?? [], []);
    const mergedCompleted = mergeUnique(cleanedCompleted, inferred);
    const migratedIndex = row?.status === "in_progress" ? resolveMigratedStepIndex(row) : undefined;

    const rowSummary = row
      ? {
          _id: row._id,
          status: row.status,
          currentStepIndex: migratedIndex ?? row.currentStepIndex,
          completedStepIds: cleanedCompleted,
          notificationPrefs: row.notificationPrefs,
          draftTurmaName: row.draftTurmaName,
          draftTurmaSchedule: row.draftTurmaSchedule,
          draftTurmaTime: row.draftTurmaTime,
          draftTurmaStartTime: row.draftTurmaStartTime,
          draftTurmaEndTime: row.draftTurmaEndTime,
          draftTurmaDays: row.draftTurmaDays,
          draftTurmaModalities: row.draftTurmaModalities,
          draftTurmaTargetAudience: row.draftTurmaTargetAudience,
          draftTurmaGender: row.draftTurmaGender,
          draftTurmaTarget: row.draftTurmaTarget,
          draftTurmaIcon: row.draftTurmaIcon,
          draftCtPhone: row.draftCtPhone,
          draftCtAddress: row.draftCtAddress,
          draftCtInstagram: row.draftCtInstagram,
          draftCtFacebook: row.draftCtFacebook,
          draftCtYoutube: row.draftCtYoutube,
          draftCtLogo: row.draftCtLogo,
          draftCtFoundedYear: row.draftCtFoundedYear,
          draftLandingHeroTitle: row.draftLandingHeroTitle,
          draftLandingHeroSubtitle: row.draftLandingHeroSubtitle,
          draftChatSubStep: row.draftChatSubStep,
          draftChatSessionTurns: row.draftChatSessionTurns,
          draftCreatedPlanNames: row.draftCreatedPlanNames,
          draftPlanName: row.draftPlanName,
          draftPlanDescription: row.draftPlanDescription,
          draftPlanAmount: row.draftPlanAmount,
          draftPlanType: row.draftPlanType,
        }
      : null;

    return {
      stepIds: [...ONBOARDING_STEP_IDS],
      row: rowSummary,
      inferredStepIds: inferred,
      mergedCompletedStepIds: mergedCompleted,
      plansCount,
      categoriesCount,
      settingsReady: !!(
        ct?.name?.trim() &&
        ct?.phone?.trim() &&
        typeof ct?.foundedYear === "number"
      ),
      landingDraftReady: !!(
        ct?.landingPage?.hero?.title?.trim() && ct?.landingPage?.hero?.subtitle?.trim()
      ),
      showOnboardingBanner: onboardingBannerVisible(row),
      progressFraction: mergedCompleted.length / Math.max(1, ONBOARDING_STEP_IDS.length),
    };
  },
});

/** Leve: só banner e progresso na sidebar (evita collect de plans/categories). */
export const getOnboardingBannerHint = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return null;

    let user;
    try {
      user = await getUserId(ctx, args.token);
    } catch {
      return null;
    }

    if (user.role !== "admin" || !user.ctId) return null;

    const row = await ctx.db
      .query("ctOnboarding")
      .withIndex("by_ct", (q) => q.eq("ctId", user.ctId!))
      .unique();

    const showOnboardingBanner = onboardingBannerVisible(row);
    const completed = row?.completedStepIds ?? [];

    return {
      showOnboardingBanner,
      progressFraction: showOnboardingBanner
        ? completed.length / Math.max(1, ONBOARDING_STEP_IDS.length)
        : 0,
    };
  },
});

export const ensureStarted = mutation({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    if (user.role !== "admin" || !user.ctId) {
      throw new Error("Acesso restrito ao dono do CT.");
    }

    const existing = await ctx.db
      .query("ctOnboarding")
      .withIndex("by_ct", (q) => q.eq("ctId", user.ctId!))
      .unique();

    if (existing) {
      const wasDismissed = existing.status === "dismissed";
      if (wasDismissed) {
        await ctx.db.patch(existing._id, {
          status: "in_progress",
          dismissedAt: undefined,
          updatedAt: Date.now(),
        });
        await insertEvent(ctx, {
          ctId: user.ctId,
          userId: user._id,
          event: "onboarding_resumed",
          metadata: JSON.stringify({
            at: Date.now(),
            reopenedFromDismiss: true,
          }),
        });
      }
      await applyModalidadesStepMigrationIfNeeded(ctx, existing);
      return existing._id;
    }

    const id = await ctx.db.insert("ctOnboarding", {
      ctId: user.ctId,
      ownerUserId: user._id,
      status: "in_progress",
      currentStepIndex: 0,
      completedStepIds: [],
      updatedAt: Date.now(),
      notificationPrefs: {
        emailAlerts: true,
        whatsappOperational: true,
        billingReminders: true,
        newStudentSignup: true,
        newStoreOrders: true,
        weeklySummary: false,
      },
    });

    await insertEvent(ctx, {
      ctId: user.ctId,
      userId: user._id,
      event: "onboarding_started",
    });

    return id;
  },
});

export const saveDraft = mutation({
  args: {
    token: v.string(),
    currentStepIndex: v.number(),
    completedStepIds: v.optional(v.array(v.string())),
    notificationPrefs: v.optional(notificationPrefsValidator),
    draftPlanName: v.optional(v.string()),
    draftPlanDescription: v.optional(v.string()),
    draftPlanAmount: v.optional(v.number()),
    draftPlanType: v.optional(v.union(v.literal("monthly"), v.literal("daily"))),
    draftTurmaName: v.optional(v.string()),
    draftTurmaSchedule: v.optional(v.string()),
    draftTurmaTime: v.optional(v.string()),
    draftTurmaStartTime: v.optional(v.string()),
    draftTurmaEndTime: v.optional(v.string()),
    draftTurmaDays: v.optional(v.array(v.number())),
    draftTurmaModalities: v.optional(v.array(v.string())),
    draftTurmaTargetAudience: v.optional(v.array(v.string())),
    draftTurmaGender: v.optional(v.array(v.string())),
    draftTurmaTarget: v.optional(v.string()),
    draftTurmaIcon: v.optional(v.string()),
    draftCtPhone: v.optional(v.string()),
    draftCtAddress: v.optional(v.string()),
    draftCtInstagram: v.optional(v.string()),
    draftCtFacebook: v.optional(v.string()),
    draftCtYoutube: v.optional(v.string()),
    draftCtLogo: v.optional(v.string()),
    draftCtFoundedYear: v.optional(v.number()),
    draftGooglePlaceId: v.optional(v.string()),
    draftGoogleMapsUrl: v.optional(v.string()),
    draftGoogleBusinessName: v.optional(v.string()),
    draftLandingHeroTitle: v.optional(v.string()),
    draftLandingHeroSubtitle: v.optional(v.string()),
    draftChatSubStep: v.optional(v.string()),
    draftChatSessionTurns: v.optional(
      v.array(
        v.object({
          stepId: v.string(),
          turnId: v.string(),
          userDisplay: v.string(),
        }),
      ),
    ),
    draftCreatedPlanNames: v.optional(v.array(v.string())),
    trackAutosave: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const user = await getUserId(ctx, args.token);

    const row = await ctx.db
      .query("ctOnboarding")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .unique();

    if (!row || row.status !== "in_progress") {
      throw new Error("Onboarding não encontrado ou já encerrado.");
    }

    const { token, trackAutosave, ...patch } = args;

    const migratedIndex = migrateStepIndexForModalidadesStep(row);
    const effectiveIndex = migratedIndex !== undefined ? migratedIndex : patch.currentStepIndex;

    await ctx.db.patch(row._id, {
      ...patch,
      currentStepIndex: effectiveIndex,
      updatedAt: Date.now(),
    });

    if (trackAutosave) {
      await insertEvent(ctx, {
        ctId,
        userId: user._id,
        event: "draft_autosaved",
        metadata: JSON.stringify({ stepIndex: args.currentStepIndex }),
      });
    }

    return row._id;
  },
});

export const markStepCompleted = mutation({
  args: {
    token: v.string(),
    stepId: v.string(),
    currentStepIndex: v.optional(v.number()),
    notificationPrefs: v.optional(notificationPrefsValidator),
    shareConfirmedAt: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const user = await getUserId(ctx, args.token);

    const row = await ctx.db
      .query("ctOnboarding")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .unique();

    if (!row || row.status !== "in_progress") {
      throw new Error("Onboarding não encontrado ou já encerrado.");
    }

    if (!ONBOARDING_STEP_IDS.includes(args.stepId as OnboardingStepId)) {
      throw new Error("Passo inválido.");
    }

    const merged = mergeUnique(row.completedStepIds, [args.stepId]);

    const nextIndex =
      args.currentStepIndex !== undefined
        ? args.currentStepIndex
        : Math.min(row.currentStepIndex + 1, ONBOARDING_STEP_IDS.length - 1);

    await ctx.db.patch(row._id, {
      completedStepIds: merged,
      currentStepIndex: nextIndex,
      notificationPrefs: args.notificationPrefs ?? row.notificationPrefs,
      shareConfirmedAt: args.shareConfirmedAt ?? row.shareConfirmedAt,
      updatedAt: Date.now(),
    });

    await insertEvent(ctx, {
      ctId,
      userId: user._id,
      event: "step_completed",
      stepId: args.stepId,
    });

    return { completedStepIds: merged, currentStepIndex: nextIndex };
  },
});

export const syncFromData = mutation({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);

    const row = await ctx.db
      .query("ctOnboarding")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .unique();

    if (!row || row.status !== "in_progress") return null;

    const ct = await ctx.db.get(ctId);
    const plansCount = (
      await ctx.db
        .query("plans")
        .withIndex("by_ct_active", (q) => q.eq("ctId", ctId).eq("active", true))
        .collect()
    ).length;

    const categoriesCount = (
      await ctx.db
        .query("categories")
        .withIndex("by_ct_active", (q) => q.eq("ctId", ctId).eq("active", true))
        .collect()
    ).length;

    const inferred = inferCompletedStepsFromCt(ct, plansCount, categoriesCount);
    const merged = mergeUnique(row.completedStepIds, inferred);

    const modalidadesIndex = migrateStepIndexForModalidadesStep(row);
    const nextIndex = resolveMigratedStepIndex(row) ?? modalidadesIndex;

    await ctx.db.patch(row._id, {
      completedStepIds: merged,
      ...(nextIndex !== undefined ? { currentStepIndex: nextIndex } : {}),
      updatedAt: Date.now(),
    });

    return { mergedCompletedStepIds: merged, inferredStepIds: inferred };
  },
});

export const dismiss = mutation({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const user = await getUserId(ctx, args.token);

    const row = await ctx.db
      .query("ctOnboarding")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .unique();

    if (!row) return null;

    await ctx.db.patch(row._id, {
      status: "dismissed",
      dismissedAt: Date.now(),
      updatedAt: Date.now(),
    });

    await insertEvent(ctx, {
      ctId,
      userId: user._id,
      event: "onboarding_dismissed",
      metadata: JSON.stringify({ completed: row.completedStepIds }),
    });

    return row._id;
  },
});

export const completeFlow = mutation({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const user = await getUserId(ctx, args.token);

    const row = await ctx.db
      .query("ctOnboarding")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .unique();

    if (!row) throw new Error("Onboarding não encontrado.");

    const now = Date.now();

    await ctx.db.patch(row._id, {
      status: "completed",
      completedAt: now,
      completedStepIds: mergeUnique(row.completedStepIds, [...ONBOARDING_STEP_IDS]),
      currentStepIndex: ONBOARDING_STEP_IDS.length - 1,
      updatedAt: now,
    });

    await insertEvent(ctx, {
      ctId,
      userId: user._id,
      event: "onboarding_completed",
    });

    return row._id;
  },
});

export const trackStepView = mutation({
  args: {
    token: v.string(),
    stepId: v.string(),
  },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const user = await getUserId(ctx, args.token);

    const row = await ctx.db
      .query("ctOnboarding")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .unique();

    if (!row || row.status !== "in_progress") return;

    await insertEvent(ctx, {
      ctId,
      userId: user._id,
      event: "step_viewed",
      stepId: args.stepId,
    });
  },
});

export const trackAbandonCheckpoint = mutation({
  args: { token: v.string(), stepId: v.string(), reason: v.optional(v.string()) },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const user = await getUserId(ctx, args.token);

    const row = await ctx.db
      .query("ctOnboarding")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .unique();

    if (!row || row.status !== "in_progress") return;

    await insertEvent(ctx, {
      ctId,
      userId: user._id,
      event: "onboarding_abandoned_checkpoint",
      stepId: args.stepId,
      metadata: JSON.stringify({
        reason: args.reason ?? "leave_onboarding_route",
        at: Date.now(),
      }),
    });
  },
});

const DEFAULT_NOTIFICATION_PREFS = {
  emailAlerts: true,
  whatsappOperational: true,
  billingReminders: true,
  newStudentSignup: true,
  newStoreOrders: true,
  weeklySummary: false,
};

export const getNotificationPrefs = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const user = await getUserId(ctx, args.token);

    if (user.role !== "admin") {
      return null;
    }

    const row = await ctx.db
      .query("ctOnboarding")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .unique();

    return { ...DEFAULT_NOTIFICATION_PREFS, ...row?.notificationPrefs };
  },
});

export const updateNotificationPrefs = mutation({
  args: {
    token: v.string(),
    notificationPrefs: notificationPrefsValidator,
  },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const user = await getUserId(ctx, args.token);

    if (user.role !== "admin") {
      throw new Error("Apenas administradores podem alterar preferências de notificação.");
    }

    const row = await ctx.db
      .query("ctOnboarding")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .unique();

    if (!row) {
      const id = await ctx.db.insert("ctOnboarding", {
        ctId,
        ownerUserId: user._id,
        status: "completed",
        currentStepIndex: ONBOARDING_STEP_IDS.length - 1,
        completedStepIds: [...ONBOARDING_STEP_IDS],
        completedAt: Date.now(),
        updatedAt: Date.now(),
        notificationPrefs: args.notificationPrefs,
      });
      return id;
    }

    await ctx.db.patch(row._id, {
      notificationPrefs: args.notificationPrefs,
      updatedAt: Date.now(),
    });

    return row._id;
  },
});
