import { query } from "./_generated/server";

export const getDiagnosticInfo = query({
  args: {},
  handler: async (ctx) => {
    const trackers = await ctx.db.query("gt_trackers").collect();
    const vehicles = await ctx.db.query("gt_vehicles").collect();
    const clients = await ctx.db.query("gt_clients").collect();

    return {
      trackerCount: trackers.length,
      vehicleCount: vehicles.length,
      clientCount: clients.length,
      trackers: trackers.map(t => ({
        imei: t.imei,
        vehicleId: t.vehicleId,
        lastLat: t.lastLatitude,
        lastLng: t.lastLongitude,
        status: t.status
      })),
      vehicles: vehicles.map(v => ({
        id: v._id,
        plate: v.plate,
        clientId: v.clientId
      }))
    };
  },
});
