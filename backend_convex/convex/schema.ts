import { defineSchema, defineTable } from "convex/server";
import { v } from "convex/values";
import { landingPageValidator } from "./lib/landingPage";
import {
  crmLeadStatusValidator,
  crmNextActionValidator,
  crmPriorityValidator,
} from "./lib/crmLeadLogic";
import {
  instructorStatusValidator,
  legacyInstructorIdValidator,
  legacyStudentIdValidator,
  memberRolesValidator,
  optionalLegacyInstructorIdValidator,
  optionalLegacyStudentIdValidator,
  partnershipApprovalStatusValidator,
  paymentStatusValidator,
  studentStatusValidator,
} from "./lib/memberTypes";

export default defineSchema({
  users: defineTable({
    name: v.string(),
    email: v.string(),
    password: v.optional(v.string()), // Hashed; ausente quando o usuário ainda não fez primeiro acesso
    ctId: v.optional(v.id("cts")),
    role: v.union(v.literal("admin"), v.literal("user"), v.literal("instructor")),
    cpf: v.optional(v.string()),
    phone: v.optional(v.string()),
    birthDate: v.optional(v.string()),
    avatarUrl: v.optional(v.string()),
    unreadNotificationCount: v.optional(v.number()),
    isVerified: v.boolean(),
    verificationToken: v.optional(v.string()),
    failedLoginAttempts: v.optional(v.number()),
    lockUntil: v.optional(v.number()),
    mustChangePassword: v.optional(v.boolean()),
    googleId: v.optional(v.string()),
    clerkId: v.optional(v.string()),
    onboardingCompleted: v.optional(v.boolean()),
    createdAt: v.number(),
  })
    .index("by_email", ["email"])
    .index("by_ct", ["ctId"])
    .index("by_ct_email", ["ctId", "email"])
    .index("by_ct_role", ["ctId", "role"])
    .index("by_verification_token", ["verificationToken"])
    .index("by_googleId", ["googleId"])
    .index("by_clerkId", ["clerkId"]),

  sessions: defineTable({
    userId: v.id("users"),
    token: v.string(),
    expiresAt: v.number(),
  })
    .index("by_token", ["token"])
    .index("by_user", ["userId"])
    .index("by_expires_at", ["expiresAt"]),

  cts: defineTable({
    name: v.string(),
    ownerName: v.string(),
    phone: v.optional(v.string()),
    subdomain: v.optional(v.string()),
    customDomain: v.optional(v.string()),
    customDomainStatus: v.optional(
      v.union(v.literal("pending"), v.literal("active"), v.literal("none")),
    ),
    customDomainPaymentStatus: v.optional(v.union(v.literal("pending"), v.literal("paid"))),
    customDomainPaymentId: v.optional(v.id("domainPayments")),
    customDomainPaidAt: v.optional(v.number()),
    description: v.optional(v.string()),
    logoUrl: v.optional(v.string()),
    primaryColor: v.optional(v.string()), // HEX color
    secondaryColor: v.optional(v.string()), // HEX color
    address: v.optional(v.string()),
    logo: v.optional(v.string()),
    email: v.optional(v.string()),
    instagram: v.optional(v.string()),
    facebook: v.optional(v.string()),
    youtube: v.optional(v.string()),
    /** Ano de abertura da academia (ex.: 2013) — usado no site público. */
    foundedYear: v.optional(v.number()),
    status: v.union(v.literal("active"), v.literal("inactive")),
    googlePlaceId: v.optional(v.string()),
    googleMapsUrl: v.optional(v.string()),
    googleBusinessName: v.optional(v.string()),
    locationConfigured: v.optional(v.boolean()),
    stripeAccountId: v.optional(v.string()),
    stripeStatus: v.optional(v.string()),
    stripeAccountCreatedAt: v.optional(v.number()),
    pilotEnabled: v.optional(v.boolean()),
    pilotStartedAt: v.optional(v.number()),
    pilotDurationDays: v.optional(v.number()),
    pilotEndsAt: v.optional(v.number()),
    /** Indica se é uma Conta Parceira / Piloto (isenta de cobrança no MRR e setup). */
    isPartner: v.optional(v.boolean()),
    planId: v.optional(v.string()),
    // Credenciais Mercado Pago para PIX Dinâmico (novo fluxo)
    mercadopagoAccessToken: v.optional(v.string()),
    mercadopagoPublicKey: v.optional(v.string()),
    mercadopago_access_token: v.optional(v.string()),
    mercadopago_public_key: v.optional(v.string()),
    mercadopago_refresh_token: v.optional(v.string()),
    mercadopago_user_id: v.optional(v.number()),
    // SIte Configuration
    landingPage: v.optional(landingPageValidator),
    publicInviteToken: v.optional(v.string()),
    modalities: v.optional(v.array(v.string())),
    customTargetAudiences: v.optional(v.array(v.string())),
    facialAttendanceEnabled: v.optional(v.boolean()),
    /**
     * Controle explícito para exibir coleta facial no cadastro público.
     * Default é desligado por segurança/LGPD.
     */
    facialPublicRegistrationEnabled: v.optional(v.boolean()),
    eventsEnabled: v.optional(v.boolean()),
    storeEnabled: v.optional(v.boolean()),
    tutorialsEnabled: v.optional(v.boolean()),
    /** Produto oferecido após matrícula no autoatendimento (ex.: bandagem). */
    onboardingBandageProductId: v.optional(v.id("storeProducts")),
    /** Tutorial exibido após matrícula no autoatendimento (ex.: como colocar bandagem). */
    onboardingBandageTutorialId: v.optional(v.id("ctTutorials")),
    /** Landing pública e editor visual do CT (default ligado quando ausente). */
    siteEnabled: v.optional(v.boolean()),
    /** Módulo de patrocinadores no painel admin (default ligado quando ausente). */
    sponsorsEnabled: v.optional(v.boolean()),
    /** Módulo de cupons de desconto (default ligado quando ausente). */
    couponsEnabled: v.optional(v.boolean()),
    /** Plano white-label: troca ícone/nome na gaveta Android após login (assets no APK). */
    brandedLauncher: v.optional(v.boolean()),
    /** Nome curto exibido na gaveta do celular (≤ 12 caracteres recomendado). */
    launcherDisplayName: v.optional(v.string()),
    ctCode: v.optional(v.string()),
    /** Plano FightFlow contratado pelo CT (gerenciado pelo hub). */
    fightflowPlanName: v.optional(v.union(
      v.literal("gratuito"),
      v.literal("starter"),
      v.literal("growth"),
      v.literal("pro"),
      v.literal("elite"),
      v.literal("white-label"),
      v.literal("Plano Embaixador"),
      v.literal("Plano Fundadores"),
    )),
    /** Status da assinatura FightFlow do CT. */
    fightflowPlanStatus: v.optional(v.union(
      v.literal("trial"),
      v.literal("active"),
      v.literal("overdue"),
      v.literal("cancelled"),
    )),
    /** Data da próxima renovação da assinatura (ms epoch). */
    fightflowPlanRenewalAt: v.optional(v.number()),
    /** Data de início da assinatura atual. */
    fightflowPlanStartedAt: v.optional(v.number()),
    /** Pix estático padrão do CT (copia e cola + metadados do recebedor). */
    pixCopiaECola: v.optional(v.string()),
    pixKey: v.optional(v.string()),
    pixRecipientName: v.optional(v.string()),
    pixRecipientCpf: v.optional(v.string()),
    pixBank: v.optional(v.string()),
    pixIdentifier: v.optional(v.string()),
    pixCity: v.optional(v.string()),
    /**
     * Patrocinadores padrão do CT. Aparecem no rodapé dos fight cards
     * (e podem ser sobrescritos por evento via `events.sponsorOverrides`).
     */
    defaultSponsors: v.optional(
      v.array(
        v.object({
          name: v.optional(v.string()),
          storageId: v.id("_storage"),
        }),
      ),
    ),
    vzapsEnabled: v.optional(v.boolean()),
    vzapsInstanceId: v.optional(v.string()),
    vzapsInstanceToken: v.optional(v.string()),
    vzapsClientToken: v.optional(v.string()),
    vzapsClientSecret: v.optional(v.string()),
    /** Template customizado para mensagens de alunos com pagamento em atraso. */
    vzapsLateMessageTemplate: v.optional(v.string()),
    /** Template customizado para mensagens de alunos com pagamento pendente. */
    vzapsPendingMessageTemplate: v.optional(v.string()),
    createdAt: v.number(),
  })
    .index("by_status", ["status"])
    .index("by_stripe_account", ["stripeAccountId"])
    .index("by_subdomain", ["subdomain"])
    .index("by_custom_domain", ["customDomain"])
    .index("by_custom_domain_status", ["customDomainStatus"])
    .index("by_public_invite_token", ["publicInviteToken"])
    .index("by_ct_code", ["ctCode"]),

  platformSettings: defineTable({
    domain_monthly_price: v.number(), // Preço em centavos ou reais
    updatedAt: v.number(),
  }),

  plans: defineTable({
    ctId: v.id("cts"),
    name: v.string(),
    description: v.optional(v.string()),
    amount: v.number(),
    type: v.optional(v.union(v.literal("monthly"), v.literal("daily"))),
    active: v.boolean(),
    stripeProductId: v.optional(v.string()),
    stripePriceId: v.optional(v.string()),
    order: v.optional(v.number()),
    /** Máximo de modalidades distintas na matrícula (ex.: 1 = plano básico). */
    maxModalities: v.optional(v.number()),
    /** Máximo de turmas selecionáveis na matrícula. */
    maxCategories: v.optional(v.number()),
    /** Permite selecionar a turma padrão (catch-all) na matrícula pública. */
    allowsDefaultCatchAll: v.optional(v.boolean()),
    /** Pix estático para planos mensais (copia e cola + metadados do recebedor). */
    pixCopiaECola: v.optional(v.string()),
    pixKey: v.optional(v.string()),
    pixRecipientName: v.optional(v.string()),
    pixRecipientCpf: v.optional(v.string()),
    pixBank: v.optional(v.string()),
    pixIdentifier: v.optional(v.string()),
    createdAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_ct_active", ["ctId", "active"])
    .index("by_type", ["type"])
    .index("by_stripe_price", ["stripePriceId"]),

  sponsorPlans: defineTable({
    ctId: v.id("cts"),
    name: v.string(),
    description: v.optional(v.string()),
    amount: v.number(),
    active: v.boolean(),
    order: v.optional(v.number()),
    benefits: v.optional(v.array(v.string())),
    pixCopiaECola: v.optional(v.string()),
    pixKey: v.optional(v.string()),
    pixRecipientName: v.optional(v.string()),
    pixRecipientCpf: v.optional(v.string()),
    pixBank: v.optional(v.string()),
    pixIdentifier: v.optional(v.string()),
    createdAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_ct_active", ["ctId", "active"]),

  sponsors: defineTable({
    ctId: v.id("cts"),
    name: v.string(),
    email: v.optional(v.string()),
    phone: v.optional(v.string()),
    website: v.optional(v.string()),
    logoStorageId: v.id("_storage"),
    tvLogoStorageId: v.optional(v.id("_storage")),
    source: v.union(v.literal("manual"), v.literal("supporter")),
    planId: v.optional(v.id("sponsorPlans")),
    status: v.union(v.literal("active"), v.literal("inactive"), v.literal("pending")),
    paymentStatus: v.union(v.literal("paid"), v.literal("pending"), v.literal("late")),
    dueDay: v.optional(v.number()),
    showOnSite: v.boolean(),
    showOnTv: v.boolean(),
    showOnFightCard: v.boolean(),
    order: v.optional(v.number()),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_ct_status", ["ctId", "status"])
    .index("by_ct_payment_status", ["ctId", "paymentStatus"])
    .index("by_ct_email", ["ctId", "email"]),

  categories: defineTable({
    ctId: v.id("cts"),
    name: v.string(),
    description: v.optional(v.string()),
    monthlyAmount: v.optional(v.number()), // Keep optional for migration
    planId: v.optional(v.id("plans")),
    schedule: v.optional(v.string()), // "2ª, 4ª e 6ª"
    time: v.optional(v.string()), // "19:00"
    startTime: v.optional(v.string()),
    endTime: v.optional(v.string()),
    days: v.optional(v.array(v.number())),
    modalities: v.optional(v.array(v.string())),
    targetAudience: v.optional(v.array(v.string())),
    gender: v.optional(v.array(v.string())),
    target: v.optional(v.string()), // "Adulto", "Infantil"
    level: v.optional(v.string()),
    teacher: v.optional(v.string()),
    instructorId: optionalLegacyInstructorIdValidator,
    /** Instrutor responsável (tabela unificada `members`). */
    instructorMemberId: v.optional(v.id("members")),
    maxStudents: v.optional(v.number()),
    iconType: v.optional(v.string()), // "karate", "boxing", "wrestling", "gym"
    active: v.boolean(),
    /** Turma padrão do CT: agrega todas as modalidades/horários; oculta na landing. */
    isDefaultCatchAll: v.optional(v.boolean()),
    stripeProductId: v.optional(v.string()), // Keep optional for migration
    stripePriceId: v.optional(v.string()), // Keep optional for migration
    createdAt: v.number(),
    /** Contagem desnormalizada de matrículas ativas (performance na landing). */
    activeEnrollmentCount: v.optional(v.number()),
  })
    .index("by_ct", ["ctId"])
    .index("by_ct_name", ["ctId", "name"])
    .index("by_ct_active", ["ctId", "active"])
    .index("by_ct_default", ["ctId", "isDefaultCatchAll"])
    .index("by_instructor", ["instructorId"])
    .index("by_instructor_member", ["instructorMemberId"])
    .index("by_plan", ["planId"])
    .index("by_stripe_product", ["stripeProductId"])
    .index("by_stripe_price", ["stripePriceId"]),

  /** Pessoas da academia: alunos, instrutores e admins em um registro unificado. */
  members: defineTable({
    ctId: v.id("cts"),
    userId: v.optional(v.id("users")),
    name: v.string(),
    email: v.optional(v.string()),
    cpf: v.optional(v.string()),
    birthDate: v.optional(v.string()),
    guardianName: v.optional(v.string()),
    guardianCpf: v.optional(v.string()),
    guardianPhone: v.optional(v.string()),
    phone: v.optional(v.string()),
    roles: memberRolesValidator,
    categoryId: v.optional(v.id("categories")),
    planId: v.optional(v.id("plans")),
    monthlyAmount: v.optional(v.number()),
    discountAmount: v.optional(v.number()),
    finalAmount: v.optional(v.number()),
    discountCouponId: v.optional(v.id("discountCoupons")),
    activatedByFullCoupon: v.optional(v.boolean()),
    partnershipApprovalStatus: partnershipApprovalStatusValidator,
    dueDay: v.optional(v.number()),
    studentStatus: v.optional(studentStatusValidator),
    paymentStatus: v.optional(paymentStatusValidator),
    stripeSubscriptionId: v.optional(v.string()),
    faceDescriptors: v.optional(v.array(v.array(v.number()))),
    notes: v.optional(v.string()),
    specialty: v.optional(v.string()),
    bio: v.optional(v.string()),
    instagram: v.optional(v.string()),
    imageStorageId: v.optional(v.union(v.id("_storage"), v.null())),
    certificateStorageId: v.optional(v.union(v.id("_storage"), v.null())),
    instructorStatus: v.optional(instructorStatusValidator),
    showOnLanding: v.optional(v.boolean()),
    landingOrder: v.optional(v.number()),
    modalities: v.optional(v.array(v.string())),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_ct_email", ["ctId", "email"])
    .index("by_ct_student_status", ["ctId", "studentStatus"])
    .index("by_ct_payment_status", ["ctId", "paymentStatus"])
    .index("by_ct_instructor_status", ["ctId", "instructorStatus"])
    .index("by_ct_category", ["ctId", "categoryId"])
    .index("by_category", ["categoryId"])
    .index("by_plan", ["planId"])
    .index("by_stripe_subscription", ["stripeSubscriptionId"])
    .index("by_ct_category_payment_status", ["ctId", "categoryId", "paymentStatus"])
    .index("by_userId", ["userId"]),

  payments: defineTable({
    ctId: v.id("cts"),
    /**
     * Aluno vinculado ao pagamento. Opcional porque inscrições públicas em
     * eventos (guest, sem cadastro) também geram um `payments` com
     * `type="event"` — nesse caso o pagador fica registrado via
     * `eventRegistrationId` + `eventRegistrations.guestName/Email/Phone`.
     */
    studentId: optionalLegacyStudentIdValidator,
    /** Membro vinculado (tabela unificada). */
    memberId: v.optional(v.id("members")),
    referenceMonth: v.string(), // e.g., "2024-05" para mensal ou "2024-05-11" para diário
    type: v.union(
      v.literal("monthly"),
      v.literal("daily"),
      v.literal("event"),
      v.literal("store"),
      v.literal("sponsor"),
    ),
    /** Apoiador vinculado — quando type="sponsor". */
    sponsorId: v.optional(v.id("sponsors")),
    /** Referência ao evento (cobrança avulsa de inscrição) — quando type="event". */
    eventId: v.optional(v.id("events")),
    /** Referência à inscrição que originou a cobrança. */
    eventRegistrationId: v.optional(v.id("eventRegistrations")),
    expectedAmount: v.number(),
    paidAmount: v.number(),
    dueDate: v.string(), // ISO date or simple string
    paidAt: v.optional(v.string()),
    paymentMethod: v.optional(
      v.union(
        v.literal("pix"),
        v.literal("credit_card"),
        v.literal("debit_card"),
        v.literal("cash"),
        v.literal("bank_transfer"),
        v.literal("stripe"),
        v.literal("partnership"),
        v.literal("other"),
      ),
    ),
    status: v.union(
      v.literal("paid"),
      v.literal("pending"),
      v.literal("late"),
      v.literal("cancelled"),
    ),
    cancelledAt: v.optional(v.number()),
    cancelReason: v.optional(v.string()),
    stripePaymentIntentId: v.optional(v.string()),
    stripeTransferId: v.optional(v.string()),
    stripeStatus: v.optional(v.string()), // 'pending', 'succeeded', 'failed', etc.
    notes: v.optional(v.string()),
    discountCouponId: v.optional(v.id("discountCoupons")),
    /** Valor do plano antes do cupom nesta cobrança (quando aplicável). */
    originalExpectedAmount: v.optional(v.number()),
    couponDiscountAmount: v.optional(v.number()),
    /** Aprovação manual de pagamento em dinheiro no cadastro público. */
    cashApprovalStatus: v.optional(v.union(v.literal("pending"), v.literal("approved"))),
    /** Comprovante de pagamento Pix manual (cadastro público). */
    paymentProofStorageId: v.optional(v.id("_storage")),
    /** Pacote de diárias: mesmo packId em todas as cobranças do pacote. */
    packId: v.optional(v.string()),
    packRole: v.optional(v.union(v.literal("lead"), v.literal("session"))),
    mercadopagoPaymentId: v.optional(v.string()),
    // Metadados do pagamento via Mercado Pago (novo fluxo Pix dinâmico)
    mercadopagoQrCode: v.optional(v.string()),
    mercadopagoQrCodeBase64: v.optional(v.string()),
    mercadopagoTicketUrl: v.optional(v.string()),
    mercadopagoStatus: v.optional(v.string()),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_ct_type", ["ctId", "type"])
    .index("by_ct_type_reference_month", ["ctId", "type", "referenceMonth"])
    .index("by_ct_reference_month", ["ctId", "referenceMonth"])
    .index("by_ct_status", ["ctId", "status"])
    .index("by_student", ["studentId"])
    .index("by_student_status", ["studentId", "status"])
    .index("by_member", ["memberId"])
    .index("by_member_status", ["memberId", "status"])
    .index("by_stripe_payment_intent", ["stripePaymentIntentId"])
    .index("by_event_registration", ["eventRegistrationId"])
    .index("by_student_reference_month", ["studentId", "referenceMonth"])
    .index("by_member_reference_month", ["memberId", "referenceMonth"])
    .index("by_sponsor", ["sponsorId"])
    .index("by_sponsor_reference_month", ["sponsorId", "referenceMonth"])
    .index("by_mercadopago_payment", ["mercadopagoPaymentId"]),

  // Loja (produtos e pedidos)
  storeProducts: defineTable({
    ctId: v.id("cts"),
    name: v.string(),
    description: v.optional(v.string()),
    priceCents: v.number(),
    imageUrl: v.optional(v.string()),
    /** Capa legada; espelha imageStorageIds[0] em gravações novas. */
    imageStorageId: v.optional(v.id("_storage")),
    /** Fotos do produto em ordem (primeira = capa na listagem). */
    imageStorageIds: v.optional(v.array(v.id("_storage"))),
    /** Estoque disponível (0 = indisponível). Ausente em registros antigos = sem controle. */
    stockQty: v.optional(v.number()),
    active: v.boolean(),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_ct_active", ["ctId", "active"]),

  storeOrders: defineTable({
    ctId: v.id("cts"),
    buyerUserId: v.optional(v.id("users")),
    buyerStudentId: optionalLegacyStudentIdValidator,
    buyerMemberId: v.optional(v.id("members")),
    guestName: v.optional(v.string()),
    guestEmail: v.optional(v.string()),
    guestPhone: v.optional(v.string()),
    status: v.union(v.literal("pending_payment"), v.literal("paid"), v.literal("cancelled")),
    fulfillment: v.union(v.literal("pickup"), v.literal("delivery")),
    totalAmountCents: v.number(),
    paymentId: v.optional(v.id("payments")),
    paidAt: v.optional(v.string()),
    paidAmountCents: v.optional(v.number()),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_ct_status", ["ctId", "status"])
    .index("by_payment", ["paymentId"]),

  storeOrderItems: defineTable({
    ctId: v.id("cts"),
    orderId: v.id("storeOrders"),
    productId: v.id("storeProducts"),
    qty: v.number(),
    unitPriceCents: v.number(),
    subtotalCents: v.number(),
    createdAt: v.number(),
  }).index("by_order", ["orderId"]),

  ctTutorials: defineTable({
    ctId: v.id("cts"),
    title: v.string(),
    description: v.optional(v.string()),
    sourceType: v.union(v.literal("youtube"), v.literal("upload")),
    youtubeVideoId: v.optional(v.string()),
    videoStorageId: v.optional(v.id("_storage")),
    sortOrder: v.optional(v.number()),
    active: v.boolean(),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_ct_active", ["ctId", "active"]),

  domainPayments: defineTable({
    ctId: v.id("cts"),
    domain: v.string(),
    amount: v.number(),
    status: v.union(v.literal("pending"), v.literal("paid")),
    qr_code: v.optional(v.string()),
    qr_code_base64: v.optional(v.string()),
    ticket_url: v.optional(v.string()),
    external_reference: v.optional(v.string()),
    mercadopagoPaymentId: v.optional(v.string()),
    paidAt: v.optional(v.number()),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_ct_domain", ["ctId", "domain"]),

  discountCoupons: defineTable({
    ctId: v.id("cts"),
    /** Código normalizado: maiúsculas, sem espaços. */
    code: v.string(),
    name: v.string(),
    description: v.optional(v.string()),
    discountType: v.union(v.literal("fixed"), v.literal("percentage")),
    discountValue: v.number(),
    active: v.boolean(),
    startsAt: v.optional(v.number()),
    expiresAt: v.optional(v.number()),
    maxUses: v.optional(v.number()),
    usedCount: v.number(),
    maxUsesPerStudent: v.optional(v.number()),
    appliesToPlanIds: v.optional(v.array(v.id("plans"))),
    appliesToCategoryIds: v.optional(v.array(v.id("categories"))),
    /** Cupom restrito a estes eventos (vazio/ausente = qualquer evento). */
    appliesToEventIds: v.optional(v.array(v.id("events"))),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_ct_code", ["ctId", "code"])
    .index("by_ct_active", ["ctId", "active"]),

  studentTestimonials: defineTable({
    ctId: v.id("cts"),
    studentId: legacyStudentIdValidator,
    memberId: v.optional(v.id("members")),
    userId: v.id("users"),
    title: v.optional(v.string()),
    text: v.string(),
    rating: v.number(), // 1-5
    status: v.union(v.literal("pending"), v.literal("approved"), v.literal("rejected")),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_student", ["studentId"])
    .index("by_member", ["memberId"])
    .index("by_ct_status", ["ctId", "status"]),

  discountCouponUses: defineTable({
    ctId: v.id("cts"),
    couponId: v.id("discountCoupons"),
    studentId: legacyStudentIdValidator,
    memberId: v.optional(v.id("members")),
    paymentId: v.optional(v.id("payments")),
    originalAmount: v.number(),
    discountAmount: v.number(),
    finalAmount: v.number(),
    usedAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_coupon", ["couponId"])
    .index("by_student", ["studentId"])
    .index("by_member", ["memberId"])
    .index("by_payment", ["paymentId"]),

  charges: defineTable({
    ctId: v.id("cts"),
    studentId: legacyStudentIdValidator,
    memberId: v.optional(v.id("members")),
    paymentId: v.optional(v.id("payments")),
    message: v.string(),
    status: v.union(
      v.literal("not_sent"),
      v.literal("sent"),
      v.literal("answered"),
      v.literal("paid"),
    ),
    sentAt: v.optional(v.number()),
    createdAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_student", ["studentId"])
    .index("by_member", ["memberId"])
    .index("by_status", ["status"])
    .index("by_ct_status", ["ctId", "status"]),

  invitations: defineTable({
    email: v.string(),
    phone: v.optional(v.string()),
    token: v.string(),
    role: v.union(v.literal("admin"), v.literal("user"), v.literal("instructor")),
    ctId: v.optional(v.id("cts")),
    status: v.union(v.literal("pending"), v.literal("accepted"), v.literal("revoked")),
    expiresAt: v.number(),
    createdAt: v.number(),
  })
    .index("by_token", ["token"])
    .index("by_email", ["email"])
    .index("by_status", ["status"])
    .index("by_ct", ["ctId"]),

  auditLogs: defineTable({
    action: v.string(),
    details: v.string(),
    userId: v.optional(v.id("users")),
    createdAt: v.number(),
  })
    .index("by_action", ["action"])
    .index("by_created_at", ["createdAt"]),

  emailLogs: defineTable({
    to: v.string(),
    subject: v.string(),
    status: v.union(v.literal("sent"), v.literal("failed")),
    error: v.optional(v.string()),
    resendId: v.optional(v.string()),
    createdAt: v.number(),
  })
    .index("by_to", ["to"])
    .index("by_status", ["status"])
    .index("by_created_at", ["createdAt"]),

  rateLimits: defineTable({
    key: v.string(), // identifier for rate limit (e.g., 'email_send:user_id')
    count: v.number(),
    lastReset: v.number(),
  }).index("by_key", ["key"]),

  enrollments: defineTable({
    studentId: legacyStudentIdValidator,
    memberId: v.optional(v.id("members")),
    categoryId: v.id("categories"),
    ctId: v.id("cts"),
    status: v.union(v.literal("active"), v.literal("cancelled")),
    createdAt: v.number(),
  })
    .index("by_student", ["studentId"])
    .index("by_student_status", ["studentId", "status"])
    .index("by_member", ["memberId"])
    .index("by_member_status", ["memberId", "status"])
    .index("by_category", ["categoryId"])
    .index("by_category_status", ["categoryId", "status"])
    .index("by_ct", ["ctId"])
    .index("by_ct_status", ["ctId", "status"])
    .index("by_student_category", ["studentId", "categoryId"])
    .index("by_member_category", ["memberId", "categoryId"]),

  archivedLeads: defineTable({
    originalId: v.string(),
    name: v.string(),
    email: v.optional(v.string()),
    city: v.string(),
    whatsapp: v.string(),
    status: v.string(),
    data: v.any(), // Guardar o JSON completo para histórico
    archivedAt: v.number(),
  }).index("by_original_id", ["originalId"]),

  archivedMembers: defineTable({
    originalId: v.string(),
    name: v.string(),
    email: v.string(),
    roles: v.array(v.string()),
    studentStatus: v.optional(v.string()),
    data: v.any(), // Guardar o JSON completo para histórico
    archivedAt: v.number(),
  }).index("by_original_id", ["originalId"]),

  crmLeads: defineTable({
    name: v.string(), // Max 100 characters validation on frontend
    email: v.optional(v.string()),
    modalities: v.array(v.string()),
    city: v.string(),
    status: crmLeadStatusValidator,
    whatsapp: v.string(),
    instagram: v.string(),
    subdomain: v.optional(v.string()),
    approachChannel: v.optional(
      v.union(
        v.literal("WhatsApp"),
        v.literal("Instagram"),
        v.literal("Telefone"),
        v.literal("Email"),
        v.literal("Presencial"),
        v.literal("Indicação"),
        v.literal("Outros"),
      ),
    ),
    // Novos campos Validação FightFlow
    ownerName: v.optional(v.string()),
    mainModality: v.optional(v.string()),
    estimatedStudents: v.optional(v.number()),
    leadOrigin: v.optional(v.string()),
    painIntensity: v.optional(v.union(v.literal("fraca"), v.literal("média"), v.literal("forte"))),
    mainPain: v.optional(v.string()),
    currentTool: v.optional(v.string()),
    generalNotes: v.optional(v.string()),
    nextStep: v.optional(v.string()),
    nextStepDate: v.optional(v.number()),
    nextAction: v.optional(crmNextActionValidator),
    nextActionDate: v.optional(v.number()),
    nextActionNotes: v.optional(v.string()),
    priority: v.optional(crmPriorityValidator),
    internalResponsible: v.optional(v.string()),
    lastContactAt: v.optional(v.number()),
    // Validação FightFlow (The Mom Test)
    validationLevel: v.optional(v.number()), // 0-11
    validationLevelIsManual: v.optional(v.boolean()),
    hasStrongPain: v.optional(v.boolean()),
    commitmentScore: v.optional(v.number()),
    willingToPay: v.optional(v.boolean()),
    accessCreated: v.optional(v.boolean()),
    linkSentToStudents: v.optional(v.boolean()),
    studentsRegistered: v.optional(v.boolean()),
    realPixHappened: v.optional(v.boolean()),
    pilotStartedAt: v.optional(v.number()),
    onboardingBlockers: v.optional(v.array(v.string())),
    featureRequests: v.optional(v.array(v.string())),
    createdAt: v.number(),
    updatedAt: v.number(),
    createdBy: v.optional(v.id("users")),
  })
    .index("by_status", ["status"])
    .index("by_city", ["city"])
    .index("by_validation_level", ["validationLevel"])
    .index("by_next_action_date", ["nextActionDate"])
    .index("by_priority", ["priority"])
    .index("by_email", ["email"]),

  validationConversations: defineTable({
    leadId: v.id("crmLeads"),
    date: v.number(),
    notes: v.string(),
    painsIdentified: v.array(v.string()),
    commitmentGiven: v.optional(v.string()),
    avoidedCompliments: v.boolean(),
    askedGoodQuestions: v.boolean(),
    nextSteps: v.optional(v.string()),
    // Novos campos detalhados
    channel: v.optional(v.string()),
    type: v.optional(v.string()),
    exactQuotes: v.optional(v.string()),
    howControlsPayments: v.optional(v.string()),
    howChargesLates: v.optional(v.string()),
    lastProblemDate: v.optional(v.string()),
    timeLost: v.optional(v.string()),
    moneyStalled: v.optional(v.string()),
    triedTools: v.optional(v.string()),
    whatWorked: v.optional(v.string()),
    whatDidntWork: v.optional(v.string()),
    whoDecidesPayment: v.optional(v.string()),
    whereMoneyComesFrom: v.optional(v.string()),
    objections: v.optional(v.string()),
    fakeComplimentSignals: v.optional(v.string()),
    concreteFacts: v.optional(v.string()),
    validationStrength: v.optional(
      v.union(v.literal("fraca"), v.literal("média"), v.literal("forte")),
    ),
    strategicInterpretation: v.optional(v.string()),
    salesImpact: v.optional(v.string()),
    productImpact: v.optional(v.string()),
    // Checklist booleano
    talkedRealFacts: v.optional(v.boolean()),
    toldLastProblem: v.optional(v.boolean()),
    triedToResolve: v.optional(v.boolean()),
    lostMoney: v.optional(v.boolean()),
    lostTime: v.optional(v.boolean()),
    askedAboutPrice: v.optional(v.boolean()),
    askedToSeeSystem: v.optional(v.boolean()),
    acceptedPilot: v.optional(v.boolean()),
    scheduledSetup: v.optional(v.boolean()),
    createdAccess: v.optional(v.boolean()),
    sentLinkToStudents: v.optional(v.boolean()),
    hadRealPix: v.optional(v.boolean()),
    acceptedToPay: v.optional(v.boolean()),
    onlyComplimented: v.optional(v.boolean()),
    createdAt: v.number(),
  }).index("by_lead", ["leadId"]),

  validationFeatureRequests: defineTable({
    leadId: v.id("crmLeads"),
    conversationId: v.optional(v.id("validationConversations")),
    featureName: v.string(),
    exactQuotes: v.optional(v.string()),
    category: v.union(
      v.literal("financeiro"),
      v.literal("cobrança"),
      v.literal("aluno"),
      v.literal("plano/turma"),
      v.literal("presença"),
      v.literal("graduação"),
      v.literal("evento"),
      v.literal("relatório"),
      v.literal("WhatsApp"),
      v.literal("desconto"),
      v.literal("onboarding"),
      v.literal("outro"),
    ),
    motivation: v.string(),
    realProblem: v.string(),
    howDoesToday: v.string(),
    preventsPurchase: v.boolean(),
    preventsUse: v.boolean(),
    savesTime: v.boolean(),
    recoversMoney: v.boolean(),
    urgency: v.union(v.literal("baixa"), v.literal("média"), v.literal("alta")),
    frequency: v.union(
      v.literal("pedido único"),
      v.literal("pedido repetido"),
      v.literal("recorrente"),
    ),
    decision: v.union(
      v.literal("essencial agora"),
      v.literal("validar manualmente antes"),
      v.literal("versão 2"),
      v.literal("cortar por enquanto"),
    ),
    decisionJustification: v.optional(v.string()),
    status: v.union(
      v.literal("novo"),
      v.literal("analisando"),
      v.literal("validando manualmente"),
      v.literal("aprovado"),
      v.literal("recusado"),
      v.literal("futuro"),
    ),
    createdAt: v.number(),
    updatedAt: v.number(),
  }).index("by_lead", ["leadId"]),

  validationLearnings: defineTable({
    title: v.string(),
    type: v.union(
      v.literal("dor do cliente"),
      v.literal("venda"),
      v.literal("onboarding"),
      v.literal("produto"),
      v.literal("preço"),
      v.literal("objeção"),
      v.literal("mensagem"),
      v.literal("público-alvo"),
      v.literal("canal"),
    ),
    description: v.string(),
    evidences: v.string(),
    leadIds: v.optional(v.array(v.id("crmLeads"))),
    conversationIds: v.optional(v.array(v.id("validationConversations"))),
    evidenceStrength: v.union(v.literal("fraca"), v.literal("média"), v.literal("forte")),
    generatedDecision: v.optional(v.string()),
    recommendedAction: v.optional(v.string()),
    deadline: v.optional(v.number()),
    status: v.union(
      v.literal("novo"),
      v.literal("aplicado"),
      v.literal("descartado"),
      v.literal("acompanhando"),
    ),
    createdAt: v.number(),
    updatedAt: v.number(),
  }),

  validationScripts: defineTable({
    title: v.string(),
    questions: v.array(v.string()),
    targetAudience: v.string(),
    createdAt: v.number(),
  }),

  validationDecisions: defineTable({
    title: v.string(),
    type: v.union(
      v.literal("construir"),
      v.literal("não construir"),
      v.literal("validar manualmente"),
      v.literal("melhorar onboarding"),
      v.literal("melhorar mensagem"),
      v.literal("cortar"),
      v.literal("adiar"),
    ),
    description: v.string(),
    evidenceUsed: v.string(),
    evidenceLevel: v.union(v.literal("baixa"), v.literal("média"), v.literal("alta")),
    relatedConversationIds: v.optional(v.array(v.id("validationConversations"))),
    relatedLeadIds: v.optional(v.array(v.id("crmLeads"))),
    relatedFeatureRequestIds: v.optional(v.array(v.id("validationFeatureRequests"))),
    expectedImpact: v.string(),
    estimatedEffort: v.union(v.literal("baixo"), v.literal("médio"), v.literal("alto")),
    priority: v.union(v.literal("baixa"), v.literal("média"), v.literal("alta")),
    finalDecisionText: v.optional(v.string()),
    rationale: v.string(),
    status: v.union(
      v.literal("proposta"),
      v.literal("aprovada"),
      v.literal("em execução"),
      v.literal("concluída"),
      v.literal("descartada"),
    ),
    createdAt: v.number(),
    updatedAt: v.number(),
  }),

  validationPilots: defineTable({
    leadId: v.id("crmLeads"),
    status: v.union(
      // Novo funil do piloto real (snake_case)
      v.literal("piloto_aceito"),
      v.literal("configuracao_pendente"),
      v.literal("ct_configurado"),
      v.literal("placa_qrcode_instalada"),
      v.literal("piloto_ativo_alunos_reais"),
      v.literal("pix_real_confirmado"),
      v.literal("valor_validado"),
      v.literal("cliente_pagante"),
      v.literal("piloto_encerrado"),
      // Compatibilidade (valores legados)
      v.literal("convidado"),
      v.literal("acesso criado"),
      v.literal("onboarding iniciado"),
      v.literal("Pix configurado nos planos"),
      v.literal("Mercado Pago conectado"),
      v.literal("planos configurados"),
      v.literal("link enviado"),
      v.literal("alunos cadastrados"),
      v.literal("Pix realizado"),
      v.literal("piloto ativo"),
      v.literal("convertido"),
      v.literal("perdido"),
    ),
    startDate: v.number(),
    limitDate: v.optional(v.number()),
    objective: v.string(),
    minGoal: v.string(),
    registeredStudentsCount: v.number(),
    pixPaymentsCount: v.number(),
    totalProcessedValue: v.number(),
    mainBlocker: v.optional(v.string()),
    nextStep: v.optional(v.string()),
    pilotResult: v.optional(v.string()),
    finalDecision: v.optional(
      v.union(
        v.literal("continuar"),
        v.literal("converter"),
        v.literal("pausar"),
        v.literal("encerrar"),
      ),
    ),
    // Checklist
    receivedInvite: v.boolean(),
    createdAccess: v.boolean(),
    enteredPanel: v.boolean(),
    configuredPixOnPlans: v.optional(v.boolean()),
    configuredPlans: v.boolean(),
    copiedLink: v.boolean(),
    sentLinkToStudents: v.boolean(),
    studentsRegistered: v.boolean(),
    firstPixHappened: v.boolean(),
    understoodPanel: v.boolean(),
    acceptedToPay: v.boolean(),
    lastInteractionAt: v.number(),
    createdAt: v.number(),
    updatedAt: v.number(),
  }).index("by_lead", ["leadId"]),

  validationOnboardingBlockers: defineTable({
    leadId: v.id("crmLeads"),
    step: v.union(
      v.literal("convite"),
      v.literal("cadastro do CT"),
      v.literal("login"),
      v.literal("primeiro acesso ao painel"),
      v.literal("configuração de Pix nos planos"),
      v.literal("conexão Mercado Pago"),
      v.literal("configuração de planos"),
      v.literal("configuração de turmas"),
      v.literal("copiar link"),
      v.literal("enviar link para alunos"),
      v.literal("alunos não entenderam"),
      v.literal("outro"),
    ),
    description: v.string(),
    probableReason: v.union(
      v.literal("falta de tempo"),
      v.literal("falta de clareza"),
      v.literal("medo de errar"),
      v.literal("dificuldade técnica"),
      v.literal("dúvida sobre Pix"),
      v.literal("dúvida sobre Pix/Mercado Pago"),
      v.literal("falta de prioridade"),
      v.literal("não viu valor suficiente"),
      v.literal("outro"),
    ),
    askedForHelp: v.boolean(),
    assistedOnboardingNeeded: v.boolean(),
    timeToResolve: v.optional(v.string()),
    solutionApplied: v.optional(v.string()),
    needsProductChange: v.boolean(),
    needsMessageChange: v.boolean(),
    needsTutorialChange: v.boolean(),
    impact: v.union(v.literal("baixo"), v.literal("médio"), v.literal("alto")),
    status: v.union(
      v.literal("aberto"),
      v.literal("em análise"),
      v.literal("resolvido"),
      v.literal("ignorado por enquanto"),
    ),
    createdAt: v.number(),
    updatedAt: v.number(),
  }).index("by_lead", ["leadId"]),

  attendance: defineTable({
    ctId: v.id("cts"),
    studentId: legacyStudentIdValidator,
    memberId: v.optional(v.id("members")),
    timestamp: v.number(),
    status: v.union(v.literal("confirmed"), v.literal("manual")),
  })
    .index("by_ct", ["ctId"])
    .index("by_student", ["studentId"])
    .index("by_member", ["memberId"])
    .index("by_ct_student", ["ctId", "studentId"])
    .index("by_ct_student_timestamp", ["ctId", "studentId", "timestamp"])
    .index("by_ct_member", ["ctId", "memberId"])
    .index("by_ct_member_timestamp", ["ctId", "memberId", "timestamp"])
    .index("by_ct_timestamp", ["ctId", "timestamp"]),

  /**
   * Eventos do CT (graduação de faixa, torneio/competição, seminário/workshop).
   * Suporta inscrição interna (alunos autenticados) ou pública (landing page) e cobrança opcional.
   */
  events: defineTable({
    ctId: v.id("cts"),
    type: v.union(v.literal("graduation"), v.literal("tournament"), v.literal("seminar")),
    title: v.string(),
    description: v.optional(v.string()),
    /** Slug único por CT — usado em /evento/:slug na landing pública. */
    slug: v.string(),
    /** Início (timestamp em ms). */
    startsAt: v.number(),
    /** Término (opcional, em ms). */
    endsAt: v.optional(v.number()),
    location: v.optional(v.string()),
    /** Subtítulo do card de duelo (ex.: "2ª edição"). */
    cardEdition: v.optional(v.string()),
    coverStorageId: v.optional(v.id("_storage")),
    status: v.union(
      v.literal("draft"),
      v.literal("published"),
      v.literal("cancelled"),
      v.literal("completed"),
    ),
    visibility: v.union(v.literal("internal"), v.literal("public")),
    /** Lotação máxima (opcional). Após atingida, novas inscrições viram waitlist. */
    capacity: v.optional(v.number()),
    registrationOpensAt: v.optional(v.number()),
    registrationClosesAt: v.optional(v.number()),
    /** Preço em centavos (BRL). 0 ou ausente = evento grátis. */
    priceCents: v.optional(v.number()),
    allowCoupons: v.optional(v.boolean()),
    /** Se true, inscrições começam como "pending" e exigem aprovação manual do admin. */
    requiresApproval: v.optional(v.boolean()),
    /** Filtros opcionais de público-alvo. Vazio = todos os alunos elegíveis. */
    modalityFilters: v.optional(v.array(v.string())),
    categoryFilters: v.optional(v.array(v.id("categories"))),
    /** Conjunto de níveis/faixas elegíveis (apenas type="graduation"). */
    eligibleLevels: v.optional(v.array(v.string())),
    /** Nível de chegada padrão pós-graduação (apenas type="graduation"). */
    targetLevel: v.optional(v.string()),
    publishedAt: v.optional(v.number()),
    completedAt: v.optional(v.number()),
    cancelledAt: v.optional(v.number()),
    createdAt: v.number(),
    updatedAt: v.number(),
    createdBy: v.optional(v.id("users")),
    /**
     * Chaveamento simples (single elimination) gerado a partir das inscrições
     * confirmadas. Apenas type="tournament". Cada partida referencia
     * eventRegistration IDs por string (para suportar BYEs).  Atualizado pela
     * mutation `generateTournamentBracket` / `setMatchResult`.
     */
    bracket: v.optional(
      v.object({
        generatedAt: v.number(),
        rounds: v.array(
          v.object({
            roundIndex: v.number(),
            matches: v.array(
              v.object({
                matchId: v.string(),
                competitorA: v.optional(v.id("eventRegistrations")),
                competitorB: v.optional(v.id("eventRegistrations")),
                winner: v.optional(v.id("eventRegistrations")),
              }),
            ),
          }),
        ),
      }),
    ),
    /**
     * Patrocinadores específicos deste evento. Quando definido (array, mesmo
     * vazio) sobrescreve o `defaultSponsors` do CT no rodapé do fight card.
     * Quando `undefined`, o card herda do CT.
     */
    sponsorOverrides: v.optional(
      v.array(
        v.object({
          name: v.optional(v.string()),
          storageId: v.id("_storage"),
        }),
      ),
    ),
  })
    .index("by_ct", ["ctId"])
    .index("by_ct_status", ["ctId", "status"])
    .index("by_ct_type", ["ctId", "type"])
    .index("by_ct_starts_at", ["ctId", "startsAt"])
    .index("by_ct_slug", ["ctId", "slug"])
    .index("by_visibility_status_starts", ["visibility", "status", "startsAt"]),

  /** Inscrições em um evento (alunos internos ou convidados públicos). */
  eventRegistrations: defineTable({
    ctId: v.id("cts"),
    eventId: v.id("events"),
    /** Aluno autenticado (quando inscrição interna). */
    studentId: optionalLegacyStudentIdValidator,
    memberId: v.optional(v.id("members")),
    /** Dados para inscrição pública (lead) ou snapshot da identificação. */
    guestName: v.optional(v.string()),
    guestEmail: v.optional(v.string()),
    guestPhone: v.optional(v.string()),
    status: v.union(
      v.literal("pending"),
      v.literal("confirmed"),
      v.literal("cancelled"),
      v.literal("waitlist"),
      v.literal("checked_in"),
    ),
    /** Pagamento atrelado (quando evento pago). */
    paymentId: v.optional(v.id("payments")),
    amountPaid: v.optional(v.number()),
    discountCouponId: v.optional(v.id("discountCoupons")),
    /** Categoria/peso/divisão informada na inscrição (torneio). */
    competitionDivision: v.optional(v.string()),
    competitionWeightKg: v.optional(v.number()),
    /** Altura em cm — usada no card paisagem (ex.: 172 → 1,72 M). */
    competitionHeightCm: v.optional(v.number()),
    /** Faixa/graduação informada na inscrição (ex.: "BRANCA", "AZUL"). */
    belt: v.optional(v.string()),
    /** Equipe/time/CT do inscrito. */
    team: v.optional(v.string()),
    /** Cidade/UF do inscrito (texto livre). */
    city: v.optional(v.string()),
    /**
     * Data de nascimento (YYYY-MM-DD) — usada para calcular idade no card
     * de duelo. Opcional; quando ausente o aluno interno cai no
     * `students.birthDate` se houver.
     */
    birthDate: v.optional(v.string()),
    /**
     * Foto do inscrito (storageId do Convex). Usada no card de duelo de
     * torneios. Subida no formulário público ou pelo admin na tabela.
     */
    photoStorageId: v.optional(v.id("_storage")),
    /** Observações livres do inscrito (alergia, comentário, etc.). */
    notes: v.optional(v.string()),
    /** Resultado em torneios (texto livre: "1º lugar", "Eliminado nas oitavas"…). */
    competitionResult: v.optional(v.string()),
    checkInAt: v.optional(v.number()),
    cancelledAt: v.optional(v.number()),
    confirmedAt: v.optional(v.number()),
    /** Token único para QR Code / link de check-in. */
    checkInToken: v.optional(v.string()),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_event", ["eventId"])
    .index("by_event_status", ["eventId", "status"])
    .index("by_student", ["studentId"])
    .index("by_member", ["memberId"])
    .index("by_ct_event", ["ctId", "eventId"])
    .index("by_check_in_token", ["checkInToken"])
    .index("by_event_student", ["eventId", "studentId"])
    .index("by_event_member", ["eventId", "memberId"]),

  /** Promoções de faixa registradas em eventos type="graduation". */
  eventGraduations: defineTable({
    ctId: v.id("cts"),
    eventId: v.id("events"),
    studentId: legacyStudentIdValidator,
    memberId: v.optional(v.id("members")),
    fromLevel: v.optional(v.string()),
    toLevel: v.string(),
    /** Instrutor responsável (opcional, mas recomendado). */
    decidedBy: optionalLegacyInstructorIdValidator,
    decidedByMemberId: v.optional(v.id("members")),
    notes: v.optional(v.string()),
    createdAt: v.number(),
  })
    .index("by_event", ["eventId"])
    .index("by_student", ["studentId"])
    .index("by_member", ["memberId"])
    .index("by_ct", ["ctId"]),

  crmCities: defineTable({
    name: v.string(),
    status: v.union(v.literal("pending"), v.literal("in_progress"), v.literal("completed")),
    state: v.string(),
    updatedAt: v.number(),
  })
    .index("by_status", ["status"])
    .index("by_name", ["name"]),

  studentInvites: defineTable({
    ctId: v.id("cts"),
    studentName: v.string(),
    studentPhone: v.optional(v.string()),
    token: v.string(),
    status: v.union(v.literal("pending"), v.literal("completed"), v.literal("expired")),
    expiresAt: v.number(),
    createdAt: v.number(),
    completedAt: v.optional(v.number()),
    studentId: optionalLegacyStudentIdValidator,
    memberId: v.optional(v.id("members")),
  })
    .index("by_token", ["token"])
    .index("by_ct", ["ctId"])
    .index("by_status", ["status"]),

  notifications: defineTable({
    userId: v.id("users"),
    title: v.string(),
    message: v.string(),
    type: v.union(v.literal("info"), v.literal("alert"), v.literal("urgent")),
    status: v.union(v.literal("read"), v.literal("unread")),
    link: v.optional(v.string()),
    action: v.optional(
      v.object({
        type: v.literal("approve_payment"),
        studentId: legacyStudentIdValidator,
        memberId: v.optional(v.id("members")),
        approvalType: v.union(v.literal("cash"), v.literal("pending")),
      }),
    ),
    createdAt: v.number(),
  })
    .index("by_user", ["userId"])
    .index("by_user_status", ["userId", "status"]),

  /** Tokens FCM/APNs para push nativo em dispositivos móveis. */
  pushDeviceTokens: defineTable({
    userId: v.id("users"),
    token: v.string(),
    platform: v.union(v.literal("android"), v.literal("ios")),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_user", ["userId"])
    .index("by_token", ["token"]),

  /** Deduplicação de lembretes de inadimplência (push/in-app). */
  billingReminderLogs: defineTable({
    ctId: v.id("cts"),
    kind: v.union(
      v.literal("student_late"),
      v.literal("student_pending"),
      v.literal("daily_summary"),
    ),
    studentId: optionalLegacyStudentIdValidator,
    memberId: v.optional(v.id("members")),
    referenceMonth: v.optional(v.string()),
    sentDate: v.string(),
    createdAt: v.number(),
    /** Nome do aluno (snapshot para exibição na tela de automação). */
    studentName: v.optional(v.string()),
    /** Telefone formatado enviado (para link wa.me). */
    phone: v.optional(v.string()),
    /** Indica se foi enviado via WhatsApp VZaps. */
    whatsappSent: v.optional(v.boolean()),
  })
    .index("by_student_month", ["studentId", "referenceMonth"])
    .index("by_member_month", ["memberId", "referenceMonth"])
    .index("by_student_month_kind_date", ["studentId", "referenceMonth", "kind", "sentDate"])
    .index("by_ct_summary_date", ["ctId", "kind", "sentDate"])
    .index("by_ct_created", ["ctId", "createdAt"])
    .index("by_created_at", ["createdAt"]),

  /** Estado persistido do onboarding de donos de CT (autosave / retomada). */
  ctOnboarding: defineTable({
    ctId: v.id("cts"),
    ownerUserId: v.id("users"),
    status: v.union(v.literal("in_progress"), v.literal("completed"), v.literal("dismissed")),
    currentStepIndex: v.number(),
    completedStepIds: v.array(v.string()),
    dismissedAt: v.optional(v.number()),
    completedAt: v.optional(v.number()),
    notificationPrefs: v.optional(
      v.object({
        emailAlerts: v.boolean(),
        whatsappOperational: v.boolean(),
        billingReminders: v.boolean(),
        newStudentSignup: v.boolean(),
        newStoreOrders: v.optional(v.boolean()),
        weeklySummary: v.boolean(),
      }),
    ),
    draftPlanName: v.optional(v.string()),
    draftPlanDescription: v.optional(v.string()),
    draftPlanAmount: v.optional(v.number()),
    draftPlanType: v.optional(v.union(v.literal("monthly"), v.literal("daily"))),
    draftTurmaName: v.optional(v.string()),
    draftTurmaSchedule: v.optional(v.string()),
    draftTurmaTime: v.optional(v.string()),
    draftTurmaStartTime: v.optional(v.string()),
    draftTurmaEndTime: v.optional(v.string()),
    draftTurmaDays: v.optional(v.array(v.number())),
    draftTurmaModalities: v.optional(v.array(v.string())),
    draftTurmaTargetAudience: v.optional(v.array(v.string())),
    draftTurmaGender: v.optional(v.array(v.string())),
    draftTurmaTarget: v.optional(v.string()),
    draftTurmaIcon: v.optional(v.string()),
    draftCtPhone: v.optional(v.string()),
    draftCtAddress: v.optional(v.string()),
    draftCtInstagram: v.optional(v.string()),
    draftCtFacebook: v.optional(v.string()),
    draftCtYoutube: v.optional(v.string()),
    draftCtLogo: v.optional(v.string()),
    draftCtFoundedYear: v.optional(v.number()),
    draftGooglePlaceId: v.optional(v.string()),
    draftGoogleMapsUrl: v.optional(v.string()),
    draftGoogleBusinessName: v.optional(v.string()),
    draftLandingHeroTitle: v.optional(v.string()),
    draftLandingHeroSubtitle: v.optional(v.string()),
    draftChatSubStep: v.optional(v.string()),
    draftChatSessionTurns: v.optional(
      v.array(
        v.object({
          stepId: v.string(),
          turnId: v.string(),
          userDisplay: v.string(),
        }),
      ),
    ),
    draftCreatedPlanNames: v.optional(v.array(v.string())),
    shareConfirmedAt: v.optional(v.number()),
    updatedAt: v.number(),
  }).index("by_ct", ["ctId"]),

  /** Eventos de analytics do funil de onboarding (funil / abandono). */
  onboardingEvents: defineTable({
    ctId: v.id("cts"),
    userId: v.id("users"),
    event: v.union(
      v.literal("onboarding_started"),
      v.literal("step_viewed"),
      v.literal("step_completed"),
      v.literal("onboarding_completed"),
      v.literal("onboarding_dismissed"),
      v.literal("onboarding_resumed"),
      v.literal("onboarding_abandoned_checkpoint"),
      v.literal("draft_autosaved"),
    ),
    stepId: v.optional(v.string()),
    metadata: v.optional(v.string()),
    createdAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_ct_created", ["ctId", "createdAt"])
    .index("by_event", ["event"])
    .index("by_created_at", ["createdAt"]),

  /** Tarefas da plataforma (painel super admin / subdomínio admin). */
  platformTasks: defineTable({
    title: v.string(),
    description: v.optional(v.string()),
    priority: v.union(
      v.literal("low"),
      v.literal("medium"),
      v.literal("high"),
      v.literal("urgent"),
    ),
    status: v.union(
      v.literal("todo"),
      v.literal("in_progress"),
      v.literal("done"),
      v.literal("cancelled"),
    ),
    assigneeId: v.optional(v.id("users")),
    dueAt: v.optional(v.number()),
    attachmentIds: v.optional(v.array(v.id("_storage"))),
    /** Nomes de arquivo na mesma ordem de attachmentIds */
    attachmentNames: v.optional(v.array(v.string())),
    /** Se preenchido, esta tarefa foi gerada por uma recorrência (hábito). */
    recurringSourceId: v.optional(v.id("platformRecurringTasks")),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_status", ["status"])
    .index("by_assignee", ["assigneeId"])
    .index("by_priority", ["priority"])
    .index("by_created_at", ["createdAt"])
    .index("by_status_created", ["status", "createdAt"])
    .index("by_assignee_created", ["assigneeId", "createdAt"])
    .searchIndex("search_tasks", {
      searchField: "title",
      filterFields: ["status", "priority", "assigneeId"],
    })
    .index("by_recurring_source", ["recurringSourceId"]),

  /**
   * Definição de tarefa recorrente (ex.: hábito diário).
   * Um job diário gera uma linha em platformTasks por dia (UTC).
   */
  platformRecurringTasks: defineTable({
    title: v.string(),
    description: v.optional(v.string()),
    priority: v.union(
      v.literal("low"),
      v.literal("medium"),
      v.literal("high"),
      v.literal("urgent"),
    ),
    frequency: v.literal("daily"),
    assigneeId: v.optional(v.id("users")),
    active: v.boolean(),
    /** Início do primeiro dia válido (UTC 00:00 do dia escolhido). */
    startsAt: v.number(),
    /** Fim do último dia válido (UTC fim do dia), opcional. */
    endsAt: v.optional(v.number()),
    /** YYYY-MM-DD (UTC) do último dia em que já geramos tarefa. */
    lastSpawnedDay: v.optional(v.string()),
    notifyOnSpawn: v.optional(v.boolean()),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_active", ["active"])
    .index("by_created_at", ["createdAt"]),

  /** Histórico de alterações por campo (auditoria fina de tarefas). */
  platformTaskRevisions: defineTable({
    taskId: v.id("platformTasks"),
    field: v.string(),
    oldValue: v.string(),
    newValue: v.string(),
    actor: v.literal("super_admin"),
    createdAt: v.number(),
  })
    .index("by_task", ["taskId"])
    .index("by_task_created", ["taskId", "createdAt"]),

  editorialPosts: defineTable({
    ctId: v.optional(v.id("cts")),
    title: v.string(),
    caption: v.string(),
    hashtags: v.optional(v.string()),
    mediaUrls: v.array(v.string()),
    mediaType: v.union(v.literal("image"), v.literal("video")),
    postType: v.optional(
      v.union(
        v.literal("feed_photo"),
        v.literal("carousel"),
        v.literal("reel"),
        v.literal("story"),
      ),
    ),
    script: v.optional(v.string()),
    scheduledAt: v.number(), // Timestamp
    status: v.union(
      v.literal("draft"),
      v.literal("scheduled"),
      v.literal("published"),
      v.literal("error"),
    ),
    campaign: v.optional(v.string()),
    isPosted: v.optional(v.boolean()),
    postedAt: v.optional(v.number()),
    views: v.optional(v.number()),
    likes: v.optional(v.number()),
    comments: v.optional(v.number()),
    instagramMediaId: v.optional(v.string()),
    metricsSyncedAt: v.optional(v.number()),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_ct_scheduled", ["ctId", "scheduledAt"])
    .index("by_status", ["status"]),

  editorialInstagramProfiles: defineTable({
    ctId: v.optional(v.id("cts")),
    instagramUsername: v.optional(v.string()),
    bio: v.optional(v.string()),
    followersCount: v.optional(v.number()),
    highlights: v.optional(v.array(v.string())),
    updatedAt: v.number(),
  }).index("by_ct", ["ctId"]),

  crmNotes: defineTable({
    leadId: v.id("crmLeads"),
    content: v.string(),
    createdAt: v.number(),
  }).index("by_lead", ["leadId"]),

  crmStatusHistory: defineTable({
    leadId: v.id("crmLeads"),
    oldStatus: v.optional(v.string()),
    newStatus: v.string(),
    createdAt: v.number(),
  }).index("by_lead", ["leadId"]),

  pilotIssues: defineTable({
    ctId: v.id("cts"),
    leadId: v.optional(v.id("crmLeads")),
    pilotId: v.optional(v.id("validationPilots")),
    title: v.string(),
    description: v.string(),
    reportedBy: v.union(
      v.literal("professor"),
      v.literal("aluno"),
      v.literal("admin"),
      v.literal("sistema"),
    ),
    area: v.union(
      v.literal("cadastro"),
      v.literal("pix"),
      v.literal("pagamentos"),
      v.literal("dashboard"),
      v.literal("inadimplentes"),
      v.literal("cupom"),
      v.literal("qr_code"),
      v.literal("eventos"),
      v.literal("loja"),
      v.literal("patrocinadores"),
      v.literal("onboarding"),
      v.literal("autenticacao"),
      v.literal("outro"),
    ),
    priority: v.union(v.literal("P0"), v.literal("P1"), v.literal("P2"), v.literal("P3")),
    status: v.union(
      v.literal("aberto"),
      v.literal("investigando"),
      v.literal("corrigindo"),
      v.literal("aguardando_teste"),
      v.literal("resolvido"),
      v.literal("descartado"),
    ),
    reproductionSteps: v.optional(v.string()),
    expectedBehavior: v.optional(v.string()),
    actualBehavior: v.optional(v.string()),
    evidenceUrl: v.optional(v.string()),
    workaround: v.optional(v.string()),
    relatedFiles: v.optional(v.array(v.string())),
    createdAt: v.number(),
    updatedAt: v.number(),
    resolvedAt: v.optional(v.number()),
    testedBy: v.optional(v.string()),
    resolutionNotes: v.optional(v.string()),
  })
    .index("by_ct", ["ctId"])
    .index("by_ct_status", ["ctId", "status"])
    .index("by_ct_priority", ["ctId", "priority"])
    .index("by_ct_area", ["ctId", "area"])
    .index("by_ct_created", ["ctId", "createdAt"]),

  pilotUsageEvents: defineTable({
    ctId: v.id("cts"),
    eventType: v.string(),
    relatedEntityId: v.optional(v.string()),
    metadata: v.optional(v.string()),
    createdAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_ct_created", ["ctId", "createdAt"])
    .index("by_ct_event", ["ctId", "eventType"])
    .index("by_created_at", ["createdAt"]),

  pilotWeeklyCheckins: defineTable({
    ctId: v.id("cts"),
    leadId: v.optional(v.id("crmLeads")),
    pilotId: v.optional(v.id("validationPilots")),
    date: v.number(),
    participants: v.optional(v.string()),
    usedThisWeek: v.optional(v.string()),
    whatWorked: v.optional(v.string()),
    whatBlocked: v.optional(v.string()),
    mostUsefulPart: v.optional(v.string()),
    doneOutsideSystem: v.optional(v.string()),
    bugsReported: v.optional(v.string()),
    featureRequests: v.optional(v.string()),
    perceivedFinancialValue: v.optional(v.string()),
    wouldContinueUsing: v.optional(v.string()),
    wouldPayAfterPilot: v.optional(v.string()),
    nextStepAgreed: v.optional(v.string()),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_ct_date", ["ctId", "date"])
    .index("by_lead", ["leadId"])
    .index("by_pilot", ["pilotId"]),

  adminSessions: defineTable({
    token: v.string(),
    expiresAt: v.number(),
    createdAt: v.number(),
  }).index("by_token", ["token"]),

  ctFinanceSnapshots: defineTable({
    ctId: v.id("cts"),
    referenceMonth: v.string(),
    expectedRevenue: v.number(),
    receivedRevenue: v.number(),
    lateRevenue: v.number(),
    updatedAt: v.number(),
  }).index("by_ct_month", ["ctId", "referenceMonth"]),

  /**
   * Pagamentos de assinatura da plataforma FightFlow realizados pelos CTs.
   * Cada registro representa um pagamento via PIX gerado para contratar ou
   * renovar um plano (Starter, Pro, White-label).
   */
  platformSubscriptionPayments: defineTable({
    ctId: v.id("cts"),
    planName: v.union(
      v.literal("starter"),
      v.literal("growth"),
      v.literal("pro"),
      v.literal("elite"),
      v.literal("white-label"),
    ),
    amountCents: v.number(),
    status: v.union(
      v.literal("pending"),
      v.literal("paid"),
      v.literal("cancelled"),
      v.literal("expired"),
    ),
    mercadopagoPaymentId: v.optional(v.string()),
    mercadopagoQrCode: v.optional(v.string()),
    mercadopagoQrCodeBase64: v.optional(v.string()),
    mercadopagoTicketUrl: v.optional(v.string()),
    mercadopagoStatus: v.optional(v.string()),
    paidAt: v.optional(v.number()),
    expiresAt: v.number(),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_ct_status", ["ctId", "status"])
    .index("by_mercadopago_payment", ["mercadopagoPaymentId"])
    .index("by_status", ["status"]),

  // ─── Planos de Assinatura FightFlow (gerenciados pelo FlowSystem CEO) ───
  fightFlowPlans: defineTable({
    nome: v.string(),           // Ex: "Plano Fundadores", "Starter", "Growth"
    precoMensal: v.number(),    // Valor em reais (ex: 97.0)
    maxAlunos: v.number(),      // Limite de alunos ativos por academia
    isAtivo: v.boolean(),       // false = plano pausado / fora de venda
    dataCriacao: v.number(),    // Date.now() — timestamp Unix em ms
  })
    // Índice primário: ordenação cronológica barata (evita full scan)
    .index("by_dataCriacao", ["dataCriacao"])
    // Índice secundário: filtrar apenas planos ativos sem scan completo
    .index("by_isAtivo", ["isAtivo"]),
});

