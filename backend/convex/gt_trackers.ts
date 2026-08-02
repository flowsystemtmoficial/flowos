import { v } from "convex/values";
import { mutation, query } from "./_generated/server";

async function assertSession(ctx: any, token: string) {
  const session = await ctx.db
    .query("sessions")
    .withIndex("by_token", (q: any) => q.eq("token", token))
    .unique();
  if (!session || session.expiresAt < Date.now()) throw new Error("Unauthorized");
  return session;
}

export const list = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    const trackers = await ctx.db.query("gt_trackers").order("desc").collect();
    const enriched = await Promise.all(
      trackers.map(async (t: any) => {
        const vehicle = t.vehicleId ? await ctx.db.get(t.vehicleId) : null;
        return { ...t, vehicle };
      })
    );
    return enriched;
  },
});

export const get = query({
  args: { token: v.string(), id: v.id("gt_trackers") },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    const tracker = await ctx.db.get(args.id);
    if (!tracker) return null;
    const vehicle = tracker.vehicleId ? await ctx.db.get(tracker.vehicleId) : null;
    return { ...tracker, vehicle };
  },
});

export const create = mutation({
  args: {
    token: v.string(),
    imei: v.string(),
    model: v.string(),
    manufacturer: v.optional(v.string()),
    simCard: v.optional(v.string()),
    simOperator: v.optional(v.string()),
    firmwareVersion: v.optional(v.string()),
    ipAddress: v.optional(v.string()),
    port: v.optional(v.number()),
    vehicleId: v.optional(v.id("gt_vehicles")),
    notes: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    const { token, ...data } = args;
    return await ctx.db.insert("gt_trackers", {
      ...data,
      status: "inactive",
      batteryLevel: undefined,
      signalStrength: undefined,
      lastSeenAt: undefined,
      lastLatitude: undefined,
      lastLongitude: undefined,
      lastSpeed: undefined,
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });
  },
});

export const update = mutation({
  args: {
    token: v.string(),
    id: v.id("gt_trackers"),
    imei: v.optional(v.string()),
    model: v.optional(v.string()),
    manufacturer: v.optional(v.string()),
    simCard: v.optional(v.string()),
    simOperator: v.optional(v.string()),
    firmwareVersion: v.optional(v.string()),
    ipAddress: v.optional(v.string()),
    port: v.optional(v.number()),
    vehicleId: v.optional(v.id("gt_vehicles")),
    status: v.optional(
      v.union(
        v.literal("online"),
        v.literal("offline"),
        v.literal("inactive"),
        v.literal("no_signal")
      )
    ),
    notes: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    const { token, id, ...updates } = args;
    await ctx.db.patch(id, { ...updates, updatedAt: Date.now() });
  },
});

export const remove = mutation({
  args: { token: v.string(), id: v.id("gt_trackers") },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    await ctx.db.delete(args.id);
  },
});

export const reportPosition = mutation({
  args: {
    imei: v.string(),
    latitude: v.number(),
    longitude: v.number(),
    speed: v.number(),
    ignition: v.boolean(),
    batteryLevel: v.optional(v.number()),
    signalStrength: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    const tracker = await ctx.db
      .query("gt_trackers")
      .withIndex("by_imei", (q) => q.eq("imei", args.imei))
      .first();

    if (!tracker) {
      return { success: false, reason: "Tracker not found" };
    }

    const now = Date.now();
    
    // Build patch updates — salva ignição real vinda do dispositivo
    const updates: any = {
      status: "online",
      lastLatitude: args.latitude,
      lastLongitude: args.longitude,
      lastSpeed: args.speed,
      lastIgnition: args.ignition, // ← Campo real de ignição do rastreador
      lastSeenAt: now,
      updatedAt: now,
    };
    
    if (args.batteryLevel !== undefined) {
      updates.batteryLevel = args.batteryLevel;
    }
    if (args.signalStrength !== undefined) {
      updates.signalStrength = args.signalStrength;
    }

    await ctx.db.patch(tracker._id, updates);

    if (tracker.vehicleId) {
      await ctx.db.insert("gt_history", {
        vehicleId: tracker.vehicleId,
        trackerId: tracker._id,
        latitude: args.latitude,
        longitude: args.longitude,
        speed: args.speed,
        ignition: args.ignition,
        timestamp: now,
      });

      // ── Lógica de Viagens (Rotas) ─────────────────────────────────────────
      const activeTrip = await ctx.db
        .query("gt_trips")
        .withIndex("by_vehicle_status", (q) =>
          q.eq("vehicleId", tracker.vehicleId!).eq("status", "active")
        )
        .first();

      const haversineDistance = (lat1: number, lon1: number, lat2: number, lon2: number) => {
        const R = 6371e3;
        const φ1 = lat1 * Math.PI / 180;
        const φ2 = lat2 * Math.PI / 180;
        const Δφ = (lat2 - lat1) * Math.PI / 180;
        const Δλ = (lon2 - lon1) * Math.PI / 180;
        const a = Math.sin(Δφ / 2) * Math.sin(Δφ / 2) +
          Math.cos(φ1) * Math.cos(φ2) *
          Math.sin(Δλ / 2) * Math.sin(Δλ / 2);
        return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
      };

      if (activeTrip) {
        // Verificar se deve finalizar a rota (parado há mais de 5 minutos sem movimento real)
        const recentHistory = await ctx.db
          .query("gt_history")
          .withIndex("by_vehicle_time", (q) => q.eq("vehicleId", tracker.vehicleId!).gt("timestamp", activeTrip.startTime))
          .order("desc")
          .take(100);
          
        let lastMovementTime = activeTrip.startTime;
        for (const pt of recentHistory) {
          if (pt.speed > 5) { // Apenas considera movimento real > 5 km/h
            lastMovementTime = pt.timestamp;
            break;
          }
        }

        const stoppedTime = now - lastMovementTime;
        const STOP_TIMEOUT = 5 * 60 * 1000; // 5 minutos

        if (args.speed <= 5 && stoppedTime > STOP_TIMEOUT) {
          // ── Finaliza a viagem — só salva se tiver distância mínima real (50m) ──
          const MIN_TRIP_DISTANCE_METERS = 50;
          if (activeTrip.distance >= MIN_TRIP_DISTANCE_METERS) {
            await ctx.db.patch(activeTrip._id, {
              status: "completed",
              endTime: now,
              endLatitude: args.latitude,
              endLongitude: args.longitude,
            });
          } else {
            // Viagem fantasma (< 50m percorridos) — deletar em vez de salvar
            await ctx.db.delete(activeTrip._id);
          }
        } else if (args.speed > 5) {
          // Atualiza distância e maxSpeed apenas se estiver em movimento real
          const lastLat = tracker.lastLatitude ?? args.latitude;
          const lastLng = tracker.lastLongitude ?? args.longitude;
          const dist = haversineDistance(lastLat, lastLng, args.latitude, args.longitude);
          
          // Só acumula distância se o salto for realista (< 500m entre pontos de 10s ≈ max 180km/h)
          const isRealisticMove = dist < 500;
          await ctx.db.patch(activeTrip._id, {
            distance: activeTrip.distance + (isRealisticMove && dist > 5 ? dist : 0),
            maxSpeed: Math.max(activeTrip.maxSpeed, args.speed),
            endLatitude: args.latitude,
            endLongitude: args.longitude,
          });
        }
      } else {
        // ── Inicia nova viagem APENAS quando há velocidade real de movimento ──
        // CORREÇÃO: Não iniciar viagem só com ignition=ON — moto parada ligada
        // criava rotas fantasma com 0km a cada reconexão do rastreador.
        if (args.speed > 5) {
          await ctx.db.insert("gt_trips", {
            vehicleId: tracker.vehicleId,
            trackerId: tracker._id,
            startTime: now,
            startLatitude: args.latitude,
            startLongitude: args.longitude,
            endLatitude: args.latitude,
            endLongitude: args.longitude,
            distance: 0,
            maxSpeed: args.speed,
            status: "active",
          });
        }
      }
    }

    return { success: true, trackerId: tracker._id, vehicleId: tracker.vehicleId };
  },
});

export const setOffline = mutation({
  args: { imei: v.string() },
  handler: async (ctx, args) => {
    const tracker = await ctx.db
      .query("gt_trackers")
      .withIndex("by_imei", (q) => q.eq("imei", args.imei))
      .first();
    if (tracker) {
      await ctx.db.patch(tracker._id, {
        status: "offline",
        updatedAt: Date.now(),
      });
    }
  },
});
