"use node";

import { v } from "convex/values";
import { internalAction } from "./_generated/server";
import { internal } from "./_generated/api";

function getHubSiteUrl(): string {
  const url = process.env.HUB_CONVEX_SITE_URL?.trim().replace(/\/$/, "");
  if (!url) {
    throw new Error("HUB_CONVEX_SITE_URL não configurado.");
  }
  return url;
}

function getHubSyncSecret(): string {
  const secret = process.env.HUB_LEAD_SYNC_SECRET;
  if (!secret) {
    throw new Error("HUB_LEAD_SYNC_SECRET não configurado.");
  }
  return secret;
}

export const syncLeadToHub = internalAction({
  args: { leadId: v.id("crmLeads") },
  returns: v.null(),
  handler: async (ctx, args) => {
    const payload = await ctx.runQuery(internal.hubSync.buildHubSyncPayload, {
      leadId: args.leadId,
    });
    if (!payload) return null;

    try {
      const response = await fetch(`${getHubSiteUrl()}/api/leads/sync-fightflow`, {
        method: "POST",
        headers: {
          Authorization: `Bearer ${getHubSyncSecret()}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify(payload),
      });

      if (!response.ok) {
        const data = (await response.json()) as { error?: string };
        console.error("Hub sync failed:", data.error ?? response.status);
      }
    } catch (error) {
      console.error("Hub sync error:", error instanceof Error ? error.message : "Unknown error");
    }

    return null;
  },
});
