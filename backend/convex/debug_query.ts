import { query } from "./_generated/server";
import { v } from "convex/values";

export const getUserInfo = query({
  args: { email: v.string() },
  handler: async (ctx, args) => {
    const user = await ctx.db
      .query("users")
      .filter((q) => q.eq(q.field("email"), args.email))
      .first();

    const client = await ctx.db
      .query("gt_clients")
      .filter((q) => q.eq(q.field("email"), args.email))
      .first();

    let trackers: any[] = [];
    if (client) {
      const vehicles = await ctx.db
        .query("gt_vehicles")
        .withIndex("by_clientId", (q) => q.eq("clientId", client._id))
        .collect();
      
      for (const v of vehicles) {
        if (v.trackerId) {
          const tracker = await ctx.db.get(v.trackerId);
          if (tracker) {
            trackers.push({
              vehicleId: v._id,
              plate: v.plate,
              trackerImei: tracker.imei
            });
          }
        }
      }
    }

    return {
      userRole: user ? user.role : null,
      userName: user ? user.name : null,
      isGtClient: !!client,
      trackers: trackers,
    };
  },
});
