import { v } from "convex/values";
import { query } from "./_generated/server";

export const listByVehicle = query({
  args: {
    token: v.string(),
    vehicleId: v.id("gt_vehicles"),
  },
  handler: async (ctx, args) => {
    // Verificar sessão (simplificado)
    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q: any) => q.eq("token", args.token))
      .unique();
    if (!session || session.expiresAt < Date.now()) throw new Error("Unauthorized");

    const trips = await ctx.db
      .query("gt_trips")
      .withIndex("by_vehicle_start", (q) => q.eq("vehicleId", args.vehicleId))
      .order("desc")
      .take(50); // Últimas 50 viagens

    return trips;
  },
});

export const getTripRoute = query({
  args: {
    token: v.string(),
    tripId: v.id("gt_trips"),
  },
  handler: async (ctx, args) => {
    const session = await ctx.db
      .query("sessions")
      .withIndex("by_token", (q: any) => q.eq("token", args.token))
      .unique();
    if (!session || session.expiresAt < Date.now()) throw new Error("Unauthorized");

    const trip = await ctx.db.get(args.tripId);
    if (!trip) throw new Error("Trip not found");

    // Buscar os pontos de histórico correspondentes ao intervalo de tempo da viagem
    const endTime = trip.endTime ?? Date.now();
    const route = await ctx.db
      .query("gt_history")
      .withIndex("by_vehicle_time", (q) => 
        q.eq("vehicleId", trip.vehicleId)
         .gte("timestamp", trip.startTime)
         .lte("timestamp", endTime)
      )
      .collect();

    return {
      trip,
      route,
    };
  },
});
