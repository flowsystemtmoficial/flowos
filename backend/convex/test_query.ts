import { query } from "./_generated/server";

export const checkData = query({
  args: {},
  handler: async (ctx) => {
    const trackers = await ctx.db.query("gt_trackers").collect();
    const clients = await ctx.db.query("gt_clients").collect();
    const vehicles = await ctx.db.query("gt_vehicles").collect();
    const users = await ctx.db.query("users").collect();

    return {
      trackersCount: trackers.length,
      clientsCount: clients.length,
      vehiclesCount: vehicles.length,
      usersCount: users.length,
      firstTracker: trackers[0] || null,
      firstClient: clients[0] || null,
    };
  },
});
