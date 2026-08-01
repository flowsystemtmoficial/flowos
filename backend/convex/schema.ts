import { defineSchema, defineTable } from "convex/server";
import { v } from "convex/values";

export default defineSchema({
  // Tabela que representa o cliente final (tenant)
  organizations: defineTable({
    name: v.string(),
    slug: v.string(),
    stripeCustomerId: v.optional(v.string()),
    createdAt: v.number(),
  }).index("by_slug", ["slug"]),

  // Tabela de usuários vinculados às organizações
  users: defineTable({
    clerkId: v.string(),
    name: v.string(),
    email: v.string(),
    role: v.union(
      v.literal("Admin"),
      v.literal("Manager"),
      v.literal("Employee")
    ),
    organizationId: v.optional(v.id("organizations")), // Opcional durante o processo inicial de onboarding
  })
    .index("by_clerkId", ["clerkId"])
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
});
