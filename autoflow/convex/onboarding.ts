// @ts-nocheck
import { v } from "convex/values";
import { mutation, query } from "./_generated/server";
import { getUserId, validateCTAccess } from "./utils";
import type { Doc, Id } from "./_generated/dataModel";

export const ONBOARDING_STEP_IDS = [
  "welcome",
  "first_vehicle",
] as const;

/** Passos do fluxo legado FightFlow — migrados para o fluxo imobiliário. */
const LEGACY_ONBOARDING_STEP_IDS = [
  "plan",
  "modalidades",
  "turma",
  "settings",
  "notifications",
] as const;

export type OnboardingStepId = (typeof ONBOARDING_STEP_IDS)[number];

const LEGACY_TO_NEW_STEP: Partial<Record<string, OnboardingStepId>> = {
  settings: "welcome",
  profile: "welcome",
  property: "first_vehicle",
  landing: "welcome",
  share: "welcome",
  plan: "welcome",
  modalidades: "welcome",
  turma: "welcome",
  notifications: "welcome",
};

const notificationPrefsValidator = v.object({
  emailAlerts: v.boolean(),
  whatsappOperational: v.boolean(),
  billingReminders: v.boolean(),
  newStudentSignup: v.boolean(),
  weeklySummary: v.boolean(),
});

function mergeUnique(existing: string[], incoming: string[]): string[] {
  const valid = new Set<string>(ONBOARDING_STEP_IDS);
  const set = new Set(
    [...existing, ...incoming].filter((id) => valid.has(id)),
  );
  return ONBOARDING_STEP_IDS.filter((id) => set.has(id));
}

function migrateLegacyCompletedStepIds(ids: string[]): string[] {
  const migrated: string[] = [];
  for (const id of ids) {
    if ((ONBOARDING_STEP_IDS as readonly string[]).includes(id)) {
      migrated.push(id);
      continue;
    }
    const mapped = LEGACY_TO_NEW_STEP[id];
    if (mapped) migrated.push(mapped);
  }
  return migrated;
}

function firstIncompleteStepIndex(completed: string[]): number {
  const done = new Set(completed);
  const idx = ONBOARDING_STEP_IDS.findIndex((id) => !done.has(id));
  return idx === -1 ? ONBOARDING_STEP_IDS.length - 1 : idx;
}

function migrateOnboardingRow(
  row: Doc<"ctOnboarding">,
  inferred: OnboardingStepId[],
): {
  completedStepIds: string[];
  currentStepIndex: number;
} {
  const migratedCompleted = mergeUnique(
    migrateLegacyCompletedStepIds(row.completedStepIds),
    inferred,
  );
  const currentStepIndex = Math.min(
    firstIncompleteStepIndex(migratedCompleted),
    ONBOARDING_STEP_IDS.length - 1,
  );
  return { completedStepIds: migratedCompleted, currentStepIndex };
}

function inferCompletedStepsFromCt(
  _ct: Doc<"cts"> | null,
  vehiclesCount: number,
): OnboardingStepId[] {
  const done: OnboardingStepId[] = ["welcome"];

  if (vehiclesCount > 0) {
    done.push("first_vehicle");
  }

  return done;
}

function onboardingBannerVisible(
  row: Doc<"ctOnboarding"> | null | undefined,
): boolean {
  if (!row) return true;
  return row.status !== "completed";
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

async function countAgencyVehicles(
  ctx: { db: { query: Function } },
  ctId: Id<"cts">,
): Promise<number> {
  const vehicles = await ctx.db
    .query("vehicles")
    .withIndex("by_agency", (q: { eq: Function }) => q.eq("agencyId", ctId))
    .collect();
  return vehicles.length;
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

    let vehiclesCount = 0;
    if (row?.status === "in_progress" || row?.status === "completed") {
      vehiclesCount = await countAgencyVehicles(ctx, user.ctId);
    }

    const inferred = inferCompletedStepsFromCt(ct, vehiclesCount);
    const cleanedCompleted = row
      ? migrateOnboardingRow(row, inferred).completedStepIds
      : [];
    const mergedCompleted = mergeUnique(cleanedCompleted, inferred);

    const migratedIndex = row
      ? migrateOnboardingRow(row, inferred).currentStepIndex
      : 0;

    const rowSummary = row
      ? {
          _id: row._id,
          status: row.status,
          currentStepIndex: migratedIndex,
          completedStepIds: cleanedCompleted,
          notificationPrefs: row.notificationPrefs,
          draftCtPhone: row.draftCtPhone,
          draftCtAddress: row.draftCtAddress,
          draftCtInstagram: row.draftCtInstagram,
          draftCtFacebook: row.draftCtFacebook,
          draftCtYoutube: row.draftCtYoutube,
          draftCtLogo: row.draftCtLogo,
          draftCtFoundedYear: row.draftCtFoundedYear,
          draftLandingHeroTitle: row.draftLandingHeroTitle,
          draftLandingHeroSubtitle: row.draftLandingHeroSubtitle,
          draftCreci: row.draftCreci,
          draftCreciState: row.draftCreciState,
          draftCtWhatsapp: row.draftCtWhatsapp,
          draftCtCity: row.draftCtCity,
          draftPropertyTitle: row.draftPropertyTitle,
          draftPropertyType: row.draftPropertyType,
          draftPropertyPurpose: row.draftPropertyPurpose,
          draftPropertyPrice: row.draftPropertyPrice,
          draftPropertyNeighborhood: row.draftPropertyNeighborhood,
        }
      : null;

    return {
      stepIds: [...ONBOARDING_STEP_IDS],
      row: rowSummary,
      inferredStepIds: inferred,
      mergedCompletedStepIds: mergedCompleted,
      vehiclesCount,
      propertiesCount: vehiclesCount,
      profileReady: false,
      landingDraftReady: false,
      showOnboardingBanner: onboardingBannerVisible(row),
      progressFraction:
        mergedCompleted.length /
        Math.max(1, ONBOARDING_STEP_IDS.length),
    };
  },
});

/** Leve: só banner e progresso na sidebar (evita collect pesado). */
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
    const completed = row
      ? migrateLegacyCompletedStepIds(row.completedStepIds)
      : [];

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
      const vehiclesCount = await countAgencyVehicles(ctx, user.ctId);
      const ct = await ctx.db.get(user.ctId);
      const inferred = inferCompletedStepsFromCt(ct, vehiclesCount);
      const migrated = migrateOnboardingRow(existing, inferred);

      const patch: Record<string, unknown> = {
        updatedAt: Date.now(),
        completedStepIds: migrated.completedStepIds,
        currentStepIndex: migrated.currentStepIndex,
      };

      if (wasDismissed) {
        patch.status = "in_progress";
        patch.dismissedAt = undefined;
      }

      await ctx.db.patch(existing._id, patch);

      if (wasDismissed) {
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

    const merged = mergeUnique(
      migrateLegacyCompletedStepIds(row.completedStepIds),
      [args.stepId],
    );

    const nextIndex =
      args.currentStepIndex !== undefined
        ? args.currentStepIndex
        : Math.min(row.currentStepIndex + 1, ONBOARDING_STEP_IDS.length - 1);

    await ctx.db.patch(row._id, {
      completedStepIds: merged,
      currentStepIndex: nextIndex,
      notificationPrefs:
        args.notificationPrefs ?? row.notificationPrefs,
      shareConfirmedAt:
        args.shareConfirmedAt ?? row.shareConfirmedAt,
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
    const vehiclesCount = await countAgencyVehicles(ctx, ctId);
    const inferred = inferCompletedStepsFromCt(ct, vehiclesCount);
    const migrated = migrateOnboardingRow(row, inferred);
    const merged = mergeUnique(migrated.completedStepIds, inferred);

    await ctx.db.patch(row._id, {
      completedStepIds: merged,
      currentStepIndex: migrated.currentStepIndex,
      updatedAt: Date.now(),
    });

    return { mergedCompletedStepIds: merged, inferredStepIds: inferred };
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