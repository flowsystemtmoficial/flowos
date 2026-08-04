import { defineSchema, defineTable } from "convex/server";
import { v } from "convex/values";

export default defineSchema({
  // Tabela que representa o cliente final (tenant)
  organizations: defineTable({
    name: v.string(),
    slug: v.string(),
    stripeCustomerId: v.optional(v.string()),
    ecosystem: v.optional(v.string()), // <--- NEW: Identifica de qual app é a org (barber, grill, etc)
    createdAt: v.number(),
  }).index("by_slug", ["slug"]),

  // Tabela de usuários vinculados às organizações
  users: defineTable({
    tokenIdentifier: v.optional(v.string()), // ID gerado pelo provedor Auth (Firebase Auth)
    clerkId: v.optional(v.string()), // <--- LEGACY
    name: v.string(),
    email: v.string(),
    username: v.optional(v.string()), // <--- NEW
    needsPasswordChange: v.optional(v.boolean()), // <--- NEW
    role: v.union(
      v.literal("Admin"),
      v.literal("Manager"),
      v.literal("Employee")
    ),
    organizationId: v.optional(v.id("organizations")), // Opcional durante o processo inicial de onboarding
  })
    .index("by_token", ["tokenIdentifier"])
    .index("by_organizationId", ["organizationId"]),

  // Tabela de Categorias de Serviço
  categories: defineTable({
    organizationId: v.id("organizations"),
    name: v.string(),
  }).index("by_organizationId", ["organizationId"]),

  // Tabela de Membros (Clientes e Funcionários)
  members: defineTable({
    organizationId: v.id("organizations"),
    name: v.string(),
    email: v.optional(v.string()),
    phone: v.optional(v.string()),
    username: v.optional(v.string()), // <--- NEW
    needsPasswordChange: v.optional(v.boolean()), // <--- NEW
    role: v.string(),
    createdAt: v.number(),
  }).index("by_organizationId", ["organizationId"]),

  // Tabela de Serviços
  services: defineTable({
    organizationId: v.id("organizations"),
    name: v.string(),
    description: v.optional(v.string()),
    priceCents: v.number(),
    durationMinutes: v.optional(v.number()),
    active: v.boolean(),
    categoryId: v.optional(v.id("categories")),
    assignedBarbers: v.optional(v.array(v.id("members"))),
    photoUrl: v.optional(v.string()),
    createdAt: v.number(),
  }).index("by_organizationId", ["organizationId"]),

  // Tabela de Transações Financeiras (Fluxo de Caixa)
  transactions: defineTable({
    organizationId: v.id("organizations"),
    title: v.string(),
    type: v.union(v.literal("income"), v.literal("expense")),
    amountCents: v.number(),
    date: v.number(),
    memberId: v.optional(v.id("members")),
    category: v.optional(v.string()),
    referenceMonth: v.optional(v.string()),
    paymentDate: v.optional(v.number()),
    observations: v.optional(v.string()),
    createdAt: v.number(),
  }).index("by_organizationId", ["organizationId"]),

  // Tabela de Agendamentos
  appointments: defineTable({
    organizationId: v.id("organizations"),
    customerName: v.string(),
    service: v.string(),
    time: v.string(),
    createdAt: v.number(),
  }).index("by_organizationId", ["organizationId"]),

  // ── GrillFlow: Mesas ─────────────────
  grill_tables: defineTable({
    organizationSlug: v.string(),
    tableNumber: v.number(),
    status: v.union(
      v.literal("livre"),
      v.literal("ocupada"),
      v.literal("fechando")
    ),
    currentTotal: v.number(),
    waiterName: v.optional(v.string()),
  }).index("by_slug_table", ["organizationSlug", "tableNumber"]),

  // ── GrillFlow: Pedidos ─────────────────
  grill_orders: defineTable({
    tableId: v.id("grill_tables"),
    items: v.array(
      v.object({
        id: v.string(),
        nome: v.string(),
        qtd: v.number(),
        preco: v.number(),
      })
    ),
    status: v.union(
      v.literal("preparando"),
      v.literal("entregue"),
      v.literal("pago")
    ),
    createdAt: v.number(),
  })
    .index("by_table", ["tableId"])
    .index("by_status", ["status"]),

  // ── GuardianTracker: Tabelas ─────────────────
  gt_clients: defineTable({
    name: v.string(),
    document: v.string(), // CPF/CNPJ
    email: v.string(),
    phone: v.string(),
    status: v.union(v.literal("active"), v.literal("inactive")),
    notes: v.optional(v.string()),
    tokenIdentifier: v.optional(v.string()),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_document", ["document"])
    .index("by_token", ["tokenIdentifier"])
    .index("by_status", ["status"]),

  gt_vehicles: defineTable({
    plate: v.string(),
    brand: v.string(),
    model: v.string(),
    year: v.number(),
    imageUrl: v.optional(v.string()),
    color: v.optional(v.string()),
    chassisNumber: v.optional(v.string()),
    engineNumber: v.optional(v.string()),
    vehicleType: v.union(v.literal("motorcycle"), v.literal("car"), v.literal("truck")),
    status: v.union(v.literal("active"), v.literal("inactive")),
    trackingStatus: v.union(v.literal("online"), v.literal("offline")),
    clientId: v.optional(v.id("gt_clients")),
    imei: v.optional(v.string()),
    simCard: v.optional(v.string()),
    simOperator: v.optional(v.string()),
    notes: v.optional(v.string()),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_plate", ["plate"])
    .index("by_client", ["clientId"])
    .index("by_status", ["status"]),

  gt_trackers: defineTable({
    imei: v.string(),
    model: v.string(),
    manufacturer: v.optional(v.string()),
    simCard: v.optional(v.string()),
    simOperator: v.optional(v.string()),
    firmwareVersion: v.optional(v.string()),
    ipAddress: v.optional(v.string()),
    port: v.optional(v.number()),
    vehicleId: v.optional(v.id("gt_vehicles")),
    status: v.union(v.literal("online"), v.literal("offline"), v.literal("inactive"), v.literal("no_signal")),
    batteryLevel: v.optional(v.number()),
    signalStrength: v.optional(v.number()),
    lastSeenAt: v.optional(v.number()),
    lastLatitude: v.optional(v.number()),
    lastLongitude: v.optional(v.number()),
    lastSpeed: v.optional(v.number()),
    lastIgnition: v.optional(v.boolean()), // Estado real de ignição (ACC) vindo do rastreador
    notes: v.optional(v.string()),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_imei", ["imei"])
    .index("by_vehicle", ["vehicleId"])
    .index("by_status", ["status"]),

  gt_commands: defineTable({
    trackerId: v.id("gt_trackers"),
    sentByUserId: v.id("users"),
    commandType: v.union(
      v.literal("block_engine"),
      v.literal("unblock_engine"),
      v.literal("request_location"),
      v.literal("reset_device"),
      v.literal("set_interval"),
      v.literal("get_info"),
      v.literal("custom")
    ),
    payload: v.optional(v.string()),
    notes: v.optional(v.string()),
    tokenIdentifier: v.optional(v.string()),
    status: v.union(v.literal("pending"), v.literal("confirmed"), v.literal("failed")),
    sentAt: v.number(),
    confirmedAt: v.optional(v.number()),
    errorMessage: v.optional(v.string()),
    createdAt: v.number(),
  })
    .index("by_tracker", ["trackerId"])
    .index("by_status", ["status"]),

  gt_alerts: defineTable({
    vehicleId: v.optional(v.id("gt_vehicles")),
    trackerId: v.optional(v.id("gt_trackers")),
    alertType: v.union(
      v.literal("speed_exceeded"),
      v.literal("geofence_exit"),
      v.literal("geofence_enter"),
      v.literal("low_battery"),
      v.literal("signal_lost"),
      v.literal("panic"),
      v.literal("engine_blocked"),
      v.literal("engine_unblocked"),
      v.literal("ignition_on"),
      v.literal("ignition_off")
    ),
    severity: v.union(v.literal("critical"), v.literal("warning"), v.literal("info")),
    message: v.string(),
    latitude: v.optional(v.number()),
    longitude: v.optional(v.number()),
    speed: v.optional(v.number()),
    acknowledged: v.boolean(),
    acknowledgedAt: v.optional(v.number()),
    acknowledgedByUserId: v.optional(v.id("users")),
    createdAt: v.number(),
  })
    .index("by_vehicle", ["vehicleId"])
    .index("by_acknowledged", ["acknowledged"])
    .index("by_severity", ["severity"]),

  gt_subscriptions: defineTable({
    vehicleId: v.optional(v.id("gt_vehicles")),
    clientId: v.optional(v.id("gt_clients")),
    userId: v.optional(v.id("users")),
    plan: v.string(),
    status: v.union(v.literal("active"), v.literal("suspended"), v.literal("cancelled"), v.literal("expired")),
    priceMonthly: v.number(),
    setupFee: v.optional(v.number()),
    startsAt: v.number(),
    expiresAt: v.number(),
    notes: v.optional(v.string()),
    tokenIdentifier: v.optional(v.string()),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_vehicle", ["vehicleId"])
    .index("by_status", ["status"]),

  gt_history: defineTable({
    vehicleId: v.id("gt_vehicles"),
    trackerId: v.id("gt_trackers"),
    latitude: v.number(),
    longitude: v.number(),
    speed: v.number(),
    ignition: v.boolean(),
    alertType: v.optional(v.string()),
    timestamp: v.number(),
  })
    .index("by_vehicle_time", ["vehicleId", "timestamp"])
    .index("by_timestamp", ["timestamp"]),

  gt_trips: defineTable({
    vehicleId: v.id("gt_vehicles"),
    trackerId: v.id("gt_trackers"),
    startTime: v.number(),
    endTime: v.optional(v.number()),
    startLatitude: v.number(),
    startLongitude: v.number(),
    endLatitude: v.optional(v.number()),
    endLongitude: v.optional(v.number()),
    distance: v.number(), // in meters
    maxSpeed: v.number(),
    status: v.union(v.literal("active"), v.literal("completed")),
  })
    .index("by_vehicle_status", ["vehicleId", "status"])
    .index("by_vehicle_start", ["vehicleId", "startTime"]),

  gt_expenses: defineTable({
    description: v.string(),
    amount: v.number(),
    quantity: v.optional(v.number()),
    unitPrice: v.optional(v.number()),
    isRecurring: v.optional(v.boolean()),
    recurringAmount: v.optional(v.number()),
    recurringUnitPrice: v.optional(v.number()),
    link: v.optional(v.string()),
    category: v.union(v.literal("equipment"), v.literal("sim_card"), v.literal("marketing"), v.literal("other")),
    date: v.number(),
    notes: v.optional(v.string()),
    tokenIdentifier: v.optional(v.string()),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_date", ["date"])
    .index("by_category", ["category"]),

  gt_plans: defineTable({
    name: v.string(),
    price: v.number(),
    setupFee: v.optional(v.number()),
    type: v.string(),
    features: v.array(v.string()),
    popular: v.optional(v.boolean()),
    active: v.boolean(),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_type", ["type"])
    .index("by_active", ["active"]),

  // ── Sistema: Configurações Globais dos Ecossistemas ─────────────────
  system_configs: defineTable({
    ecosystem: v.union(
      v.literal("guardian_tracker"),
      v.literal("barber_flow"),
      v.literal("grill_flow"),
      v.literal("flowos_admin")
    ),
    convexUrl: v.string(),
    clerkPublishableKey: v.optional(v.string()),
    firebaseProjectId: v.optional(v.string()),
    googleMapsKey: v.optional(v.string()),
    notes: v.optional(v.string()),
    updatedAt: v.number(),
  }).index("by_ecosystem", ["ecosystem"]),
});
