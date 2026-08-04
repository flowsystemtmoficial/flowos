import { v } from "convex/values";
import { mutation, query } from "./_generated/server";

// Helper to determine auth level: Admin (can see all) vs Client (can see only theirs)
async function getAuthContext(ctx: any) {
  const identity = await ctx.auth.getUserIdentity();
  if (!identity) {
    throw new Error("Usuário não autenticado.");
  }

  // 1. Check Se é Cliente pelo token
  const clientByToken = await ctx.db
    .query("gt_clients")
    .withIndex("by_token", (q: any) => q.eq("tokenIdentifier", identity.tokenIdentifier))
    .unique();

  if (clientByToken) {
    return { isAdmin: false, clientId: clientByToken._id };
  }

  // 2. Check Se é Cliente por email (fallback/auto-link)
  if (identity.email) {
    const clientByEmail = await ctx.db
      .query("gt_clients")
      .filter((q) => q.eq(q.field("email"), identity.email))
      .first();

    if (clientByEmail) {
      await ctx.db.patch(clientByEmail._id, { tokenIdentifier: identity.tokenIdentifier });
      return { isAdmin: false, clientId: clientByEmail._id };
    }
  }

  // 3. Check Se é System Admin
  const user = await ctx.db
    .query("users")
    .withIndex("by_token", (q: any) => q.eq("tokenIdentifier", identity.tokenIdentifier))
    .unique();
    
  if (user && user.role === "Admin") {
    if (!user.organizationId) {
      return { isAdmin: true, clientId: null };
    }
  }

  console.log("[AuthContext] Access Denied for token:", identity.tokenIdentifier);
  // Retorna isAdmin false e clientId nulo para que as consultas não quebrem a UI, mas retornem array vazio.
  return { isAdmin: false, clientId: null };
}

async function assertSession(ctx: any, token: string) {
  const session = await ctx.db
    .query("sessions")
    .withIndex("by_token", (q: any) => q.eq("token", token))
    .unique();
  if (!session || session.expiresAt < Date.now()) throw new Error("Unauthorized");
  return session;
}

export const list = query({
  args: {},
  handler: async (ctx) => {
    const authCtx = await getAuthContext(ctx);
    let vehicles;

    if (authCtx.isAdmin) {
      vehicles = await ctx.db.query("gt_vehicles").order("desc").collect();
    } else {
      vehicles = await ctx.db
        .query("gt_vehicles")
        .withIndex("by_client", (q: any) => q.eq("clientId", authCtx.clientId))
        .collect();
      // O convex sort padrao não permite misturar indice com order("desc") depois, 
      // precisaremos ordernar no array caso necessite, ou apenas revertemos.
      vehicles.reverse();
    }

    const enriched = await Promise.all(
      vehicles.map(async (v: any) => {
        const client = v.clientId ? await ctx.db.get(v.clientId) : null;
        return { ...v, client };
      })
    );
    return enriched;
  },
});

export const create = mutation({
  args: {
    plate: v.string(),
    brand: v.string(),
    model: v.string(),
    year: v.number(),
    vehicleType: v.union(v.literal("motorcycle"), v.literal("car"), v.literal("truck")),
    clientId: v.id("gt_clients"),
    trackerId: v.optional(v.id("gt_trackers")),
    color: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Unauthorized");

    const { trackerId, ...vehicleData } = args;

    const vehicleId = await ctx.db.insert("gt_vehicles", {
      ...vehicleData,
      status: "active",
      trackingStatus: "offline",
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });

    // Se um rastreador foi passado, vincula ele ao veículo
    if (trackerId) {
      await ctx.db.patch(trackerId, {
        vehicleId: vehicleId,
        updatedAt: Date.now(),
      });
    }

    return vehicleId;
  },
});

export const update = mutation({
  args: {
    token: v.string(),
    id: v.id("gt_vehicles"),
    plate: v.optional(v.string()),
    brand: v.optional(v.string()),
    model: v.optional(v.string()),
    year: v.optional(v.number()),
    color: v.optional(v.string()),
    chassisNumber: v.optional(v.string()),
    engineNumber: v.optional(v.string()),
    vehicleType: v.optional(
      v.union(v.literal("motorcycle"), v.literal("car"), v.literal("truck"))
    ),
    clientId: v.optional(v.id("gt_clients")),
    imei: v.optional(v.string()),
    simCard: v.optional(v.string()),
    simOperator: v.optional(v.string()),
    status: v.optional(v.union(v.literal("active"), v.literal("inactive"))),
    notes: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    const { token, id, ...updates } = args;
    await ctx.db.patch(id, { ...updates, updatedAt: Date.now() });
  },
});

export const updateByClient = mutation({
  args: {
    id: v.id("gt_vehicles"),
    plate: v.optional(v.string()),
    brand: v.optional(v.string()),
    model: v.optional(v.string()),
    year: v.optional(v.number()),
    color: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const authCtx = await getAuthContext(ctx);
    if (authCtx.isAdmin) {
      // Allow admin as well or throw? Let's allow but normally client uses this.
      // But we need to ensure the vehicle exists.
    }
    
    const vehicle = await ctx.db.get(args.id);
    if (!vehicle) {
      throw new Error("Veículo não encontrado");
    }

    // Se for cliente, validar se o veículo pertence a ele
    if (!authCtx.isAdmin && vehicle.clientId !== authCtx.clientId) {
      throw new Error("Veículo não pertence a este cliente.");
    }
    
    const { id, ...updates } = args;
    await ctx.db.patch(id, { ...updates, updatedAt: Date.now() });
  },
});

export const remove = mutation({
  args: { token: v.string(), id: v.id("gt_vehicles") },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    await ctx.db.delete(args.id);
  },
});
