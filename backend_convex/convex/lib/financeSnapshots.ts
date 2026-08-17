import type { Id } from "../_generated/dataModel";
import type { MutationCtx, QueryCtx } from "../_generated/server";
import { getCurrentReferenceMonth } from "./referenceMonth";
import { loadOpenPaymentsForCt, sumLateMonthlyReceivables } from "./lateMonthlyPayments";
import { collectPaymentsForMonth } from "./financialReport";
import { paymentCountsTowardReceivables } from "./paymentReceivables";
import { loadBillableFinanceContext } from "./billableFinance";

export async function refreshCtFinanceSnapshot(
  ctx: MutationCtx,
  ctId: Id<"cts">,
  referenceMonth?: string,
) {
  const month = referenceMonth ?? getCurrentReferenceMonth(new Date());

  const { billableMemberIds, billableMemberById, expectedRevenue } =
    await loadBillableFinanceContext(ctx, ctId);

  const openPayments = await loadOpenPaymentsForCt(ctx, ctId);
  const lateRevenue = sumLateMonthlyReceivables(openPayments, billableMemberIds);

  const monthPayments = await collectPaymentsForMonth(ctx, ctId, month);
  const receivedRevenue = monthPayments
    .filter((p) => p.status === "paid" && paymentCountsTowardReceivables(p, billableMemberById))
    .reduce((acc, p) => acc + p.paidAmount, 0);

  const existing = await ctx.db
    .query("ctFinanceSnapshots")
    .withIndex("by_ct_month", (q) => q.eq("ctId", ctId).eq("referenceMonth", month))
    .unique();

  const payload = {
    ctId,
    referenceMonth: month,
    expectedRevenue,
    receivedRevenue,
    lateRevenue,
    updatedAt: Date.now(),
  };

  if (existing) {
    await ctx.db.patch(existing._id, payload);
    return existing._id;
  }

  return await ctx.db.insert("ctFinanceSnapshots", payload);
}

export async function readCtFinanceSnapshot(
  ctx: QueryCtx,
  ctId: Id<"cts">,
  referenceMonth: string,
) {
  return await ctx.db
    .query("ctFinanceSnapshots")
    .withIndex("by_ct_month", (q) => q.eq("ctId", ctId).eq("referenceMonth", referenceMonth))
    .unique();
}
