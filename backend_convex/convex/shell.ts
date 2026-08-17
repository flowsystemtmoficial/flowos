import { v } from "convex/values";
import { query } from "./_generated/server";
import { getUserId } from "./utils";
import { buildMyCTSummary } from "./lib/ctResponses";
import {
  loadLateMonthlyByStudentForCt,
  loadOpenPaymentsForCt,
  sumLateMonthlyReceivables,
} from "./lib/lateMonthlyPayments";
import { loadBillableFinanceContext } from "./lib/billableFinance";
import { ONBOARDING_STEP_IDS } from "./onboarding";
import type { Doc } from "./_generated/dataModel";

function onboardingBannerVisible(row: Doc<"ctOnboarding"> | null | undefined): boolean {
  if (!row) return true;
  if (row.status === "completed" || row.status === "dismissed") return false;
  return row.status === "in_progress";
}

const financeSummaryValidator = v.object({
  expectedRevenue: v.number(),
  lateRevenue: v.number(),
});

const lateStatsValidator = v.object({
  lateStudentsCount: v.number(),
  pendingChargesCount: v.number(),
});

const onboardingHintValidator = v.object({
  showOnboardingBanner: v.boolean(),
  progressFraction: v.number(),
});

export const getAdminShellContext = query({
  args: { token: v.optional(v.string()) },
  returns: v.union(
    v.object({
      ct: v.any(),
      financeSummary: financeSummaryValidator,
      lateStats: lateStatsValidator,
      unreadCount: v.number(),
      onboardingHint: onboardingHintValidator,
    }),
    v.null(),
  ),
  handler: async (ctx, args) => {
    if (!args.token) return null;

    let user;
    try {
      user = await getUserId(ctx, args.token);
    } catch {
      return null;
    }

    if (user.role !== "admin" || !user.ctId) return null;

    const ctId = user.ctId;
    const ct = await ctx.db.get("cts", ctId);
    if (!ct) return null;

    const unreadCount =
      user.unreadNotificationCount ??
      (
        await ctx.db
          .query("notifications")
          .withIndex("by_user_status", (q) => q.eq("userId", user._id).eq("status", "unread"))
          .collect()
      ).length;

    const referenceMonth = `${new Date().getFullYear()}-${String(new Date().getMonth() + 1).padStart(2, "0")}`;
    const financeSnapshot = await ctx.db
      .query("ctFinanceSnapshots")
      .withIndex("by_ct_month", (q) => q.eq("ctId", ctId).eq("referenceMonth", referenceMonth))
      .unique();

    const { billableMemberIds, expectedRevenue: billableExpectedRevenue } =
      await loadBillableFinanceContext(ctx, ctId);

    const [ctSummary, openPayments, lateByStudent, pendingCharges, onboardingRow] =
      await Promise.all([
        buildMyCTSummary(ctx, ct, user.email),
        financeSnapshot ? Promise.resolve([]) : loadOpenPaymentsForCt(ctx, ctId),
        loadLateMonthlyByStudentForCt(ctx, ctId, billableMemberIds),
        ctx.db
          .query("charges")
          .withIndex("by_ct_status", (q) => q.eq("ctId", ctId).eq("status", "not_sent"))
          .collect(),
        ctx.db
          .query("ctOnboarding")
          .withIndex("by_ct", (q) => q.eq("ctId", ctId))
          .unique(),
      ]);

    const expectedRevenue = financeSnapshot?.expectedRevenue ?? billableExpectedRevenue;
    const lateRevenue =
      financeSnapshot?.lateRevenue ?? sumLateMonthlyReceivables(openPayments, billableMemberIds);

    const showOnboardingBanner = onboardingBannerVisible(onboardingRow);
    const completed = onboardingRow?.completedStepIds ?? [];

    return {
      ct: ctSummary,
      financeSummary: { expectedRevenue, lateRevenue },
      lateStats: {
        lateStudentsCount: lateByStudent.size,
        pendingChargesCount: pendingCharges.length,
      },
      unreadCount,
      onboardingHint: {
        showOnboardingBanner,
        progressFraction: showOnboardingBanner
          ? completed.length / Math.max(1, ONBOARDING_STEP_IDS.length)
          : 0,
      },
    };
  },
});
