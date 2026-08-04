import { v } from "convex/values";
import { mutation, query } from "./_generated/server";

// ─────────────────────────────────────────────────────────────────────────────
// Helpers
// ─────────────────────────────────────────────────────────────────────────────
async function assertSession(ctx: any, token: string) {
  const session = await ctx.db
    .query("sessions")
    .withIndex("by_token", (q: any) => q.eq("token", token))
    .unique();
  if (!session || session.expiresAt < Date.now()) throw new Error("Unauthorized");
  return session;
}

function formatDuration(ms: number): string {
  const totalMinutes = Math.floor(ms / 60000);
  const hours = Math.floor(totalMinutes / 60);
  const minutes = totalMinutes % 60;
  if (hours === 0) return `${minutes}m`;
  if (minutes === 0) return `${hours}h`;
  return `${hours}h ${minutes}m`;
}

// ─────────────────────────────────────────────────────────────────────────────
// Haversine distance in meters between two lat/lng points
// ─────────────────────────────────────────────────────────────────────────────
function haversineMeters(lat1: number, lng1: number, lat2: number, lng2: number): number {
  const R = 6371000;
  const dLat = ((lat2 - lat1) * Math.PI) / 180;
  const dLng = ((lng2 - lng1) * Math.PI) / 180;
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos((lat1 * Math.PI) / 180) *
      Math.cos((lat2 * Math.PI) / 180) *
      Math.sin(dLng / 2) ** 2;
  return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

// ─────────────────────────────────────────────────────────────────────────────
// getVehicleStops
// Detecta janelas de parada do veículo (velocidade=0 por ≥5min no mesmo raio).
// Retorna array de StopEvent já formatado para exibição na UI.
// ─────────────────────────────────────────────────────────────────────────────
export const getVehicleStops = query({
  args: {
    vehicleId: v.string(),
    timestampRange: v.object({
      start: v.number(),
      end: v.number(),
    }),
  },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Unauthorized");

    const records: any[] = await ctx.db
      .query("gt_history")
      .withIndex("by_vehicle_time", (q: any) =>
        q
          .eq("vehicleId", args.vehicleId)
          .gte("timestamp", args.timestampRange.start)
          .lte("timestamp", args.timestampRange.end)
      )
      .order("asc")
      .collect();

    if (records.length < 2) return [];

    // ... resto do código igual ...

    // ── Algoritmo de agrupamento de paradas ──────────────────────────────────
    const STOP_RADIUS_METERS = 50;    // raio máximo para considerar "mesmo local"
    const MIN_STOP_MS = 5 * 60 * 1000; // 5 minutos mínimos

    const stops: {
      lat: number;
      lng: number;
      startTime: number;
      endTime: number;
      durationMs: number;
      durationString: string;
    }[] = [];

    let stopStartIndex: number | null = null;
    let stopOriginLat = 0;
    let stopOriginLng = 0;

    for (let i = 0; i < records.length; i++) {
      const r = records[i];
      // Veículo parado: velocidade <= 2 km/h ou ignição desligada
      const isSlowOrStopped = (r.speed ?? 0) <= 2 || r.ignition === false;

      if (isSlowOrStopped) {
        if (stopStartIndex === null) {
          // Início de um candidato a parada
          stopStartIndex = i;
          stopOriginLat = r.latitude;
          stopOriginLng = r.longitude;
        } else {
          // Verifica se ainda está no mesmo raio de origem
          const dist = haversineMeters(stopOriginLat, stopOriginLng, r.latitude, r.longitude);
          if (dist > STOP_RADIUS_METERS) {
            // Saiu do raio — encerra a parada anterior e inicia uma nova
            const startRec = records[stopStartIndex];
            const prevRec = records[i - 1];
            const durationMs = prevRec.timestamp - startRec.timestamp;
            if (durationMs >= MIN_STOP_MS) {
              stops.push({
                lat: stopOriginLat,
                lng: stopOriginLng,
                startTime: startRec.timestamp,
                endTime: prevRec.timestamp,
                durationMs,
                durationString: formatDuration(durationMs),
              });
            }
            stopStartIndex = i;
            stopOriginLat = r.latitude;
            stopOriginLng = r.longitude;
          }
        }
      } else {
        // Veículo em movimento — encerra parada se houver uma aberta
        if (stopStartIndex !== null) {
          const startRec = records[stopStartIndex];
          const prevRec = records[i - 1];
          const durationMs = prevRec.timestamp - startRec.timestamp;
          if (durationMs >= MIN_STOP_MS) {
            stops.push({
              lat: stopOriginLat,
              lng: stopOriginLng,
              startTime: startRec.timestamp,
              endTime: prevRec.timestamp,
              durationMs,
              durationString: formatDuration(durationMs),
            });
          }
          stopStartIndex = null;
        }
      }
    }

    // Verifica se o veículo ainda estava parado no último registro
    if (stopStartIndex !== null) {
      const startRec = records[stopStartIndex];
      const lastRec = records[records.length - 1];
      const durationMs = lastRec.timestamp - startRec.timestamp;
      if (durationMs >= MIN_STOP_MS) {
        stops.push({
          lat: stopOriginLat,
          lng: stopOriginLng,
          startTime: startRec.timestamp,
          endTime: lastRec.timestamp,
          durationMs,
          durationString: formatDuration(durationMs),
        });
      }
    }

    return stops;
  },
});

export const getVehicleTimeline = query({
  args: {
    vehicleId: v.id("gt_vehicles"),
    startDay: v.number(), // timestamp
    endDay: v.number(), // timestamp
  },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Unauthorized");
    const history = await ctx.db
      .query("gt_history")
      .withIndex("by_vehicle_time", (q: any) =>
        q
          .eq("vehicleId", args.vehicleId)
          .gte("timestamp", args.startDay)
          .lte("timestamp", args.endDay)
      )
      .collect();
    return history;
  },
});

// ─────────────────────────────────────────────────────────────────────────────
// getVehicleHistory
// Busca o histórico de posições de um veículo dentro de um intervalo de tempo.
// Retorna um array cronológico (mais antigo → mais recente) com lat/lng/speed.
// ─────────────────────────────────────────────────────────────────────────────
export const getVehicleHistory = query({
  args: {
    vehicleId: v.string(), // Aceita string para flexibilidade no cliente Flutter
    timestampRange: v.object({
      start: v.number(), // epoch ms - início do intervalo
      end: v.number(),   // epoch ms - fim do intervalo
    }),
  },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Unauthorized");

    // Busca com o índice composto já existente (vehicleId + timestamp)
    // O índice 'by_vehicle_time' retorna resultados ordenados por timestamp (asc)
    const records = await ctx.db
      .query("gt_history")
      .withIndex("by_vehicle_time", (q: any) =>
        q
          .eq("vehicleId", args.vehicleId)
          .gte("timestamp", args.timestampRange.start)
          .lte("timestamp", args.timestampRange.end)
      )
      .order("asc")
      .collect();

    // Mapeia para um formato leve — apenas os campos necessários para a Polyline
    return records.map((r: any) => ({
      latitude: r.latitude as number,
      longitude: r.longitude as number,
      speed: r.speed as number,
      timestamp: r.timestamp as number,
    }));
  },
});

export const addPosition = mutation({
  args: {
    vehicleId: v.id("gt_vehicles"),
    trackerId: v.id("gt_trackers"),
    latitude: v.number(),
    longitude: v.number(),
    speed: v.number(),
    ignition: v.boolean(),
    alertType: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    return await ctx.db.insert("gt_history", {
      ...args,
      timestamp: Date.now(),
    });
  },
});
