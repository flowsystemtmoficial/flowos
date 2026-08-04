import { v } from "convex/values";
import { mutation, query } from "./_generated/server";

// Helper to determine auth level: Admin (can see all) vs Client (can see only theirs)
async function getAuthContext(ctx: any) {
  const identity = await ctx.auth.getUserIdentity();
  if (!identity) {
    console.error("[AuthContext] No identity found in ctx.auth");
    throw new Error("Unauthorized");
  }

  console.log("[AuthContext] Identity found:", identity.tokenIdentifier);

  // 1. Check if it's a client by token
  const client = await ctx.db
    .query("gt_clients")
    .withIndex("by_token", (q: any) => q.eq("tokenIdentifier", identity.tokenIdentifier))
    .unique();
    
  if (client) {
    console.log("[AuthContext] User is Client:", client.name, "ID:", client._id);
    return { isAdmin: false, clientId: client._id };
  }

  // 2. Check if it's a client by email
  if (identity.email) {
    console.log("[AuthContext] Searching client by email:", identity.email);
    const clientByEmail = await ctx.db
      .query("gt_clients")
      .filter((q) => q.eq(q.field("email"), identity.email))
      .first();
    if (clientByEmail) {
      console.log("[AuthContext] Found Client by Email. Auto-syncing token identifier...");
      await ctx.db.patch(clientByEmail._id, { tokenIdentifier: identity.tokenIdentifier });
      return { isAdmin: false, clientId: clientByEmail._id };
    }
  }

  // 3. Check if it's an admin (in users table)
  // Apenas usuários Administradores que NÃO pertencem a uma organização (Tenant) são System Admins
  const user = await ctx.db
    .query("users")
    .withIndex("by_token", (q: any) => q.eq("tokenIdentifier", identity.tokenIdentifier))
    .unique();
    
  if (user && user.role === "Admin") {
    if (!user.organizationId) {
      console.log("[AuthContext] User is System Admin:", user.name);
      return { isAdmin: true, clientId: null };
    } else {
      console.log("[AuthContext] User is a Tenant Admin (not System Admin):", user.name);
    }
  }
  
  // 4. Fallback: If identity is valid but not found or not admin
  console.warn("User not found in users or gt_clients, or not Admin. Identity:", identity.tokenIdentifier);
  throw new Error("Acesso negado: Usuário não é cliente nem administrador.");
}

export const list = query({
  args: {}, // No more token arg required
  handler: async (ctx) => {
    const authCtx = await getAuthContext(ctx);
    console.log("[gt_trackers:list] AuthContext:", JSON.stringify(authCtx));
    let trackers;
    
    if (authCtx.isAdmin) {
      console.log("[gt_trackers:list] Admin detected, collecting all trackers...");
      trackers = await ctx.db.query("gt_trackers").order("desc").collect();
    } else {
      console.log("[gt_trackers:list] Client detected (ID: " + authCtx.clientId + "), filtering...");
      // Busca todos os veículos deste cliente
      const vehicles = await ctx.db
        .query("gt_vehicles")
        .withIndex("by_client", (q: any) => q.eq("clientId", authCtx.clientId))
        .collect();

      console.log("[gt_trackers:list] Vehicles found for client:", vehicles.length);
      const vehicleIds = new Set(vehicles.map((v: any) => v._id.toString()));
      
      // Busca rastreadores vinculados a esses veículos
      const allTrackers = await ctx.db.query("gt_trackers").order("desc").collect();
      console.log("[gt_trackers:list] Total trackers in DB:", allTrackers.length);

      trackers = allTrackers.filter((t: any) => t.vehicleId && vehicleIds.has(t.vehicleId.toString()));
      console.log("[gt_trackers:list] Trackers after filter:", trackers.length);
    }

    // Enriquece o rastreador com os dados do Veículo e do Cliente (necessário para o App)
    const enriched = await Promise.all(
      trackers.map(async (t: any) => {
        const vehicle = t.vehicleId ? await ctx.db.get(t.vehicleId) : null;
        if (vehicle) {
          const client = vehicle.clientId ? await ctx.db.get(vehicle.clientId) : null;
          return { ...t, vehicle: { ...vehicle, client } };
        }
        return { ...t, vehicle: null };
      })
    );
    return enriched;
  },
});

export const get = query({
  args: { id: v.id("gt_trackers") },
  handler: async (ctx, args) => {
    const authCtx = await getAuthContext(ctx);
    const tracker = await ctx.db.get(args.id);
    if (!tracker) return null;
    
    if (!authCtx.isAdmin) {
      // Ensure this tracker belongs to the client's vehicle
      if (!tracker.vehicleId) throw new Error("Unauthorized");
      const vehicle = await ctx.db.get(tracker.vehicleId);
      if (!vehicle || vehicle.clientId !== authCtx.clientId) {
        throw new Error("Unauthorized");
      }
    }
    
    const vehicle = tracker.vehicleId ? await ctx.db.get(tracker.vehicleId) : null;
    return { ...tracker, vehicle };
  },
});

export const create = mutation({
  args: {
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
    const authCtx = await getAuthContext(ctx);
    if (!authCtx.isAdmin) throw new Error("Apenas administradores podem criar rastreadores.");
    
    return await ctx.db.insert("gt_trackers", {
      ...args,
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
    const authCtx = await getAuthContext(ctx);
    if (!authCtx.isAdmin) throw new Error("Apenas administradores podem atualizar rastreadores.");
    const { id, ...updates } = args;
    await ctx.db.patch(id, { ...updates, updatedAt: Date.now() });
  },
});

export const remove = mutation({
  args: { id: v.id("gt_trackers") },
  handler: async (ctx, args) => {
    const authCtx = await getAuthContext(ctx);
    if (!authCtx.isAdmin) throw new Error("Apenas administradores podem remover rastreadores.");
    await ctx.db.delete(args.id);
  },
});

export const unlinkVehicle = mutation({
  args: { id: v.id("gt_trackers") },
  handler: async (ctx, args) => {
    const authCtx = await getAuthContext(ctx);
    if (!authCtx.isAdmin) throw new Error("Apenas administradores podem desvincular rastreadores.");

    await ctx.db.patch(args.id, {
      vehicleId: undefined,
      status: "inactive",
      updatedAt: Date.now(),
    });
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
