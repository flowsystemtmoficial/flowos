import { internal } from "../_generated/api";
import type { Id } from "../_generated/dataModel";
import type { MutationCtx } from "../_generated/server";

/** Agenda atualização do snapshot financeiro sem bloquear a mutation chamadora. */
export async function scheduleFinanceSnapshotRefresh(ctx: MutationCtx, ctId: Id<"cts">) {
  await ctx.scheduler.runAfter(0, internal.financeSnapshotJobs.refreshSnapshot, { ctId });
}
