import { defineSchema, defineTable } from "convex/server";
import { v } from "convex/values";
import { heroStatValidator } from "./lib/landingStats";
import {
  crmLeadStatusValidator,
  crmNextActionValidator,
  crmPriorityValidator,
} from "./lib/crmLeadLogic";
import {
  clientTypeValidator,
  pipelineStageValidator,
  userRoleValidator,
} from "./lib/realEstateValidators";
import {
  vehicleCostCategoryValidator,
  vehicleSourceTypeValidator,
  vehicleStatusValidator,
  vehicleTypeValidator,
} from "./lib/vehicleValidators";
import {
  vehicleInstallmentStatusValidator,
  vehiclePaymentMethodValidator,
  vehicleSaleStatusValidator,
} from "./lib/vehicleSaleValidators";

export default defineSchema({
  users: defineTable({
    name: v.string(),
    email: v.string(),
    password: v.optional(v.string()), // Hashed; ausente quando o usuário ainda não fez primeiro acesso
    ctId: v.optional(v.id("cts")),
    role: userRoleValidator,
    cpf: v.optional(v.string()),
    birthDate: v.optional(v.string()),
    avatarUrl: v.optional(v.string()),
    isVerified: v.boolean(),
    verificationToken: v.optional(v.string()),
    failedLoginAttempts: v.optional(v.number()),
    lockUntil: v.optional(v.number()),
    createdAt: v.number(),
  })
    .index("by_email", ["email"])
    .index("by_ct", ["ctId"])
    .index("by_ct_email", ["ctId", "email"])
    .index("by_verification_token", ["verificationToken"]),

  sessions: defineTable({
    userId: v.id("users"),
    token: v.string(),
    expiresAt: v.number(),
  })
    .index("by_token", ["token"])
    .index("by_user", ["userId"]),

  cts: defineTable({
    name: v.string(),
    ownerName: v.string(),
    phone: v.optional(v.string()),
    subdomain: v.optional(v.string()),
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
    /** Ano de fundação da imobiliária — usado no site público. */
    foundedYear: v.optional(v.number()),
    /** CRECI da imobiliária */
    creci: v.optional(v.string()),
    creciState: v.optional(v.string()),
    whatsapp: v.optional(v.string()),
    status: v.union(v.literal("active"), v.literal("inactive")),
    googlePlaceId: v.optional(v.string()),
    googleMapsUrl: v.optional(v.string()),
    googleBusinessName: v.optional(v.string()),
    locationConfigured: v.optional(v.boolean()),
    pilotEnabled: v.optional(v.boolean()),
    pilotStartedAt: v.optional(v.number()),
    pilotDurationDays: v.optional(v.number()),
    pilotEndsAt: v.optional(v.number()),
    dashboardBanner: v.optional(
      v.object({
        backgroundImage: v.optional(v.string()),
        backgroundImageId: v.optional(v.id("_storage")),
      }),
    ),
    landingPage: v.optional(
      v.object({
        hero: v.optional(
          v.object({
            tagline: v.optional(v.string()),
            title: v.optional(v.string()),
            subtitle: v.optional(v.string()),
            backgroundImage: v.optional(v.string()),
            backgroundImageId: v.optional(v.id("_storage")),
            stats: v.optional(v.array(heroStatValidator)),
          }),
        ),
        about: v.optional(
          v.object({
            title: v.string(),
            subtitle: v.optional(v.string()),
            description: v.string(),
            image: v.optional(v.string()),
            badgeYear: v.optional(v.string()),
            badgeLabel: v.optional(v.string()),
            features: v.optional(
              v.array(
                v.object({
                  title: v.string(),
                  description: v.string(),
                  icon: v.optional(v.string()),
                }),
              ),
            ),
          }),
        ),
        contact: v.optional(
          v.object({
            whatsapp: v.optional(v.string()),
            googleMapsUrl: v.optional(v.string()),
          }),
        ),
      }),
    ),
    publicInviteToken: v.optional(v.string()),
    modalities: v.optional(v.array(v.string())),
    customTargetAudiences: v.optional(v.array(v.string())),
    createdAt: v.number(),
  })
    .index("by_status", ["status"])
    .index("by_subdomain", ["subdomain"])
    .index("by_public_invite_token", ["publicInviteToken"]),

  platformSettings: defineTable({
    domain_monthly_price: v.number(), // Preço em centavos ou reais
    updatedAt: v.number(),
  }),

  vehicles: defineTable({
    agencyId: v.id("cts"),
    name: v.string(),
    vehicleType: vehicleTypeValidator,
    plateOrChassis: v.string(),
    sourceType: vehicleSourceTypeValidator,
    sourceName: v.string(),
    purchaseDate: v.optional(v.number()),
    saleDate: v.optional(v.number()),
    fipeValue: v.optional(v.number()),
    fipeBrandCode: v.optional(v.string()),
    fipeModelCode: v.optional(v.string()),
    fipeYearCode: v.optional(v.string()),
    salePrice: v.optional(v.number()),
    status: vehicleStatusValidator,
    notes: v.optional(v.string()),
    photoStorageId: v.optional(v.id("_storage")),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_agency", ["agencyId"])
    .index("by_agency_type", ["agencyId", "vehicleType"])
    .index("by_agency_status", ["agencyId", "status"])
    .index("by_agency_type_status", ["agencyId", "vehicleType", "status"])
    .index("by_agency_plate", ["agencyId", "plateOrChassis"]),

  agencyDashboardSnapshots: defineTable({
    agencyId: v.id("cts"),
    stats: v.any(),
    updatedAt: v.number(),
  }).index("by_agency", ["agencyId"]),

  vehicleCostItems: defineTable({
    vehicleId: v.id("vehicles"),
    agencyId: v.id("cts"),
    category: vehicleCostCategoryValidator,
    description: v.string(),
    amount: v.number(),
    createdAt: v.number(),
  })
    .index("by_vehicle", ["vehicleId"])
    .index("by_agency", ["agencyId"]),

  vehicleModelPhotos: defineTable({
    vehicleType: vehicleTypeValidator,
    fipeBrandCode: v.string(),
    fipeModelCode: v.string(),
    displayName: v.string(),
    photoStorageId: v.id("_storage"),
    uploadedByAgencyId: v.id("cts"),
    createdAt: v.number(),
    updatedAt: v.number(),
  }).index("by_fipe_model", ["vehicleType", "fipeBrandCode", "fipeModelCode"]),

  vehicleSales: defineTable({
    agencyId: v.id("cts"),
    vehicleId: v.id("vehicles"),
    clientId: v.id("clients"),
    totalAmount: v.number(),
    downPayment: v.optional(v.number()),
    installmentCount: v.number(),
    firstDueDate: v.string(),
    status: vehicleSaleStatusValidator,
    notes: v.optional(v.string()),
    saleDate: v.number(),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_agency", ["agencyId"])
    .index("by_vehicle", ["vehicleId"])
    .index("by_client", ["clientId"])
    .index("by_agency_status", ["agencyId", "status"]),

  vehicleInstallments: defineTable({
    saleId: v.id("vehicleSales"),
    agencyId: v.id("cts"),
    vehicleId: v.id("vehicles"),
    clientId: v.id("clients"),
    installmentNumber: v.number(),
    dueDate: v.string(),
    expectedAmount: v.number(),
    paidAmount: v.number(),
    status: vehicleInstallmentStatusValidator,
    paymentMethod: v.optional(vehiclePaymentMethodValidator),
    paidAt: v.optional(v.string()),
    paymentProofStorageId: v.optional(v.id("_storage")),
    notes: v.optional(v.string()),
    dueReminderSentFor: v.optional(v.string()),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_sale", ["saleId"])
    .index("by_vehicle", ["vehicleId"])
    .index("by_client", ["clientId"])
    .index("by_agency", ["agencyId"])
    .index("by_agency_status", ["agencyId", "status"])
    .index("by_agency_dueDate", ["agencyId", "dueDate"])
    .index("by_dueDate", ["dueDate"]),

  clients: defineTable({
    agencyId: v.id("cts"),
    userId: v.optional(v.id("users")),
    name: v.string(),
    email: v.optional(v.string()),
    phone: v.optional(v.string()),
    cpf: v.optional(v.string()),
    type: clientTypeValidator,
    pipelineStage: pipelineStageValidator,
    budget: v.optional(v.number()),
    preferences: v.optional(v.string()),
    notes: v.optional(v.string()),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_agency", ["agencyId"])
    .index("by_agency_stage", ["agencyId", "pipelineStage"])
    .index("by_user", ["userId"]),

  invitations: defineTable({
    email: v.string(),
    phone: v.optional(v.string()),
    token: v.string(),
    role: userRoleValidator,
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
    .index("by_priority", ["priority"]),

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

  crmCities: defineTable({
    name: v.string(),
    status: v.union(v.literal("pending"), v.literal("in_progress"), v.literal("completed")),
    state: v.string(),
    updatedAt: v.number(),
  })
    .index("by_status", ["status"])
    .index("by_name", ["name"]),

  notifications: defineTable({
    userId: v.id("users"),
    title: v.string(),
    message: v.string(),
    type: v.union(v.literal("info"), v.literal("alert"), v.literal("urgent")),
    status: v.union(v.literal("read"), v.literal("unread")),
    link: v.optional(v.string()),
    createdAt: v.number(),
  })
    .index("by_user", ["userId"])
    .index("by_user_status", ["userId", "status"]),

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
    draftCreci: v.optional(v.string()),
    draftCreciState: v.optional(v.string()),
    draftCtWhatsapp: v.optional(v.string()),
    draftCtCity: v.optional(v.string()),
    draftPropertyTitle: v.optional(v.string()),
    draftPropertyType: v.optional(v.string()),
    draftPropertyPurpose: v.optional(v.string()),
    draftPropertyPrice: v.optional(v.number()),
    draftPropertyNeighborhood: v.optional(v.string()),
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
    .index("by_event", ["event"]),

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
    .index("by_ct_event", ["ctId", "eventType"]),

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

  infinityPayAccounts: defineTable({
    ctId: v.id("cts"),
    status: v.union(v.literal("connected"), v.literal("disconnected"), v.literal("needs_reauth")),
    /**
     * InfinityTag / handle do recebedor. A API pública de checkout identifica
     * quem recebe o dinheiro por esse campo.
     */
    handle: v.string(),
    dueRemindersEnabled: v.optional(v.boolean()),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_ct", ["ctId"])
    .index("by_handle", ["handle"]),

  paymentCharges: defineTable({
    provider: v.literal("infinitypay"),
    ctId: v.id("cts"),
    installmentId: v.optional(v.id("vehicleInstallments")),
    amount: v.number(),
    currency: v.literal("BRL"),
    expiresAt: v.optional(v.number()),
    status: v.union(
      v.literal("created"),
      v.literal("pending"),
      v.literal("paid"),
      v.literal("expired"),
      v.literal("canceled"),
      v.literal("failed"),
    ),
    providerInvoiceSlug: v.optional(v.string()),
    providerTransactionNsu: v.optional(v.string()),
    orderNsu: v.string(),
    checkoutUrl: v.string(),
    receiptUrl: v.optional(v.string()),
    captureMethod: v.optional(v.union(v.literal("pix"), v.literal("credit_card"))),
    paidAmount: v.optional(v.number()),
    paidAt: v.optional(v.number()),
    rawLastEvent: v.optional(v.string()),
    createdAt: v.number(),
    updatedAt: v.number(),
  })
    .index("by_ct_status", ["ctId", "status"])
    .index("by_order_nsu", ["orderNsu"])
    .index("by_installment", ["installmentId"])
    .index("by_provider_invoice_slug", ["providerInvoiceSlug"]),

  paymentWebhookEvents: defineTable({
    provider: v.literal("infinitypay"),
    /**
     * Idempotência: como a API não garante um eventId explícito, guardamos um
     * hash determinístico do payload (ou invoice_slug+transaction_nsu).
     */
    eventId: v.string(),
    receivedAt: v.number(),
    processedAt: v.optional(v.number()),
    status: v.union(v.literal("received"), v.literal("processed"), v.literal("ignored")),
    raw: v.string(),
  }).index("by_provider_event", ["provider", "eventId"]),
});
// Note: `cts` table serves as agencies (imobiliárias) in AutoFlow
