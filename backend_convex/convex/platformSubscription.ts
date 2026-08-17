import { v } from "convex/values";
import {
  query,
  action,
  mutation,
  internalMutation,
  internalQuery,
} from "./_generated/server";
import { internal } from "./_generated/api";
import { validateCTAccess } from "./utils";

// ---------------------------------------------------------------------------
// Definição dos planos da plataforma FightFlow
// ---------------------------------------------------------------------------

const PLATFORM_PLANS = [
  {
    id: "starter" as const,
    name: "Starter",
    description: "Ideal para academias em crescimento",
    amountCents: 6700, // R$ 67,00
    maxStudents: 80,
    maxInstructors: 2,
    features: [
      "Até 80 alunos",
      "Até 2 instrutores",
      "Gestão de mensalidades",
      "Chamada por foto (facial)",
      "App personalizado",
      "Suporte por WhatsApp",
    ],
    highlighted: false,
  },
  {
    id: "growth" as const,
    name: "Growth",
    description: "Para academias em expansão rápida",
    amountCents: 9700, // R$ 97,00
    maxStudents: 200,
    maxInstructors: 5,
    features: [
      "Até 200 alunos",
      "Até 5 instrutores",
      "Gestão de mensalidades",
      "Chamada por foto (facial)",
      "App personalizado",
      "Suporte por WhatsApp",
    ],
    highlighted: false,
  },
  {
    id: "pro" as const,
    name: "Pro",
    description: "Para academias consolidadas",
    amountCents: 14700, // R$ 147,00
    maxStudents: 500,
    maxInstructors: 10,
    features: [
      "Até 500 alunos",
      "Até 10 instrutores",
      "Gestão de mensalidades",
      "Chamada por foto (facial)",
      "App personalizado",
      "Loja online",
      "Eventos e graduações",
      "Marketing e tutoriais",
      "Suporte prioritário",
    ],
    highlighted: true,
  },
  {
    id: "elite" as const,
    name: "Elite",
    description: "Para academias que buscam alta performance",
    amountCents: 24700, // R$ 247,00
    maxStudents: null, // ilimitado
    maxInstructors: null,
    features: [
      "Alunos ilimitados",
      "Instrutores ilimitados",
      "Tudo do plano Pro",
      "Relatórios e dashboards financeiros avançados",
      "Suporte prioritário VIP",
    ],
    highlighted: false,
  },
  {
    id: "white-label" as const,
    name: "White-label",
    description: "Sua academia com domínio próprio e identidade total",
    amountCents: 44700, // R$ 447,00
    maxStudents: null,
    maxInstructors: null,
    features: [
      "Tudo do plano Elite",
      "Domínio personalizado",
      "Remoção da marca FightFlow",
      "Launcher personalizado",
      "Onboarding dedicado",
      "Suporte VIP",
    ],
    highlighted: false,
  },
];

// ---------------------------------------------------------------------------
// Helpers internos
// ---------------------------------------------------------------------------

const PLATFORM_MP_ACCESS_TOKEN_ENV = "PLATFORM_MERCADOPAGO_ACCESS_TOKEN";
const PIX_EXPIRY_MS = 30 * 60 * 1000; // 30 minutos

async function createPlatformPixPayment(args: {
  accessToken: string;
  amountCents: number;
  planName: string;
  ctName: string;
  idempotencyKey: string;
}): Promise<{
  success: boolean;
  error?: string;
  mercadopagoPaymentId?: string;
  mercadopagoStatus?: string;
  mercadopagoQrCode?: string;
  mercadopagoQrCodeBase64?: string;
  mercadopagoTicketUrl?: string;
}> {
  try {
    const amountBRL = args.amountCents / 100;
    const response = await fetch("https://api.mercadopago.com/v1/payments", {
      method: "POST",
      headers: {
        Authorization: `Bearer ${args.accessToken}`,
        "Content-Type": "application/json",
        "X-Idempotency-Key": args.idempotencyKey,
      },
      body: JSON.stringify({
        transaction_amount: amountBRL,
        description: `FightFlow - Plano ${args.planName} - ${args.ctName}`,
        payment_method_id: "pix",
        payer: {
          email: "contato@fightflowtm.com.br",
          first_name: "Academia",
          last_name: args.ctName.substring(0, 40),
        },
        date_of_expiration: new Date(Date.now() + PIX_EXPIRY_MS).toISOString(),
      }),
    });

    if (!response.ok) {
      const errData = await response.json().catch(() => ({}));
      return {
        success: false,
        error: (errData as any).message || `HTTP ${response.status}`,
      };
    }

    const data = await response.json() as any;
    const transactionData = data.point_of_interaction?.transaction_data;

    return {
      success: true,
      mercadopagoPaymentId: String(data.id),
      mercadopagoStatus: data.status,
      mercadopagoQrCode: transactionData?.qr_code,
      mercadopagoQrCodeBase64: transactionData?.qr_code_base64,
      mercadopagoTicketUrl: transactionData?.ticket_url,
    };
  } catch (e: any) {
    return { success: false, error: e.message || "Erro de rede" };
  }
}

// ---------------------------------------------------------------------------
// Queries públicas
// ---------------------------------------------------------------------------

/** Retorna os planos disponíveis da plataforma (sem autenticação). */
export const listPlatformPlans = query({
  args: {},
  handler: async () => {
    return PLATFORM_PLANS;
  },
});

/** Retorna o plano atual do CT autenticado e dados de assinatura. */
export const getMyPlan = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const ct = await ctx.db.get(ctId);
    if (!ct) throw new Error("CT não encontrado.");

    const planName = ct.fightflowPlanName ?? "gratuito";
    const planStatus = ct.fightflowPlanStatus ?? "trial";
    const renewalAt = ct.fightflowPlanRenewalAt ?? null;
    const startedAt = ct.fightflowPlanStartedAt ?? null;

    // Busca o último pagamento pendente (se houver um QR Code ativo)
    const pendingPayment = await ctx.db
      .query("platformSubscriptionPayments")
      .withIndex("by_ct_status", (q) =>
        q.eq("ctId", ctId).eq("status", "pending"),
      )
      .order("desc")
      .first();

    // Histórico de pagamentos pagos (últimos 12)
    const paymentHistory = await ctx.db
      .query("platformSubscriptionPayments")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .order("desc")
      .take(12);

    const planInfo = PLATFORM_PLANS.find((p) => p.id === planName) ?? null;

    return {
      ctId,
      ctName: ct.name,
      planName,
      planStatus,
      renewalAt,
      startedAt,
      planInfo,
      pendingPayment: pendingPayment
        ? {
            _id: pendingPayment._id,
            planName: pendingPayment.planName,
            amountCents: pendingPayment.amountCents,
            status: pendingPayment.status,
            mercadopagoPaymentId: pendingPayment.mercadopagoPaymentId,
            mercadopagoQrCode: pendingPayment.mercadopagoQrCode,
            mercadopagoQrCodeBase64: pendingPayment.mercadopagoQrCodeBase64,
            mercadopagoTicketUrl: pendingPayment.mercadopagoTicketUrl,
            mercadopagoStatus: pendingPayment.mercadopagoStatus,
            expiresAt: pendingPayment.expiresAt,
            createdAt: pendingPayment.createdAt,
          }
        : null,
      paymentHistory: paymentHistory.map((p) => ({
        _id: p._id,
        planName: p.planName,
        amountCents: p.amountCents,
        status: p.status,
        paidAt: p.paidAt,
        createdAt: p.createdAt,
        mercadopagoQrCode: p.mercadopagoQrCode,
        mercadopagoQrCodeBase64: p.mercadopagoQrCodeBase64,
        mercadopagoTicketUrl: p.mercadopagoTicketUrl,
        expiresAt: p.expiresAt,
      })),
    };
  },
});

/** Verifica status de pagamento de upgrade via polling. */
export const pollUpgradePayment = query({
  args: {
    token: v.string(),
    subscriptionPaymentId: v.id("platformSubscriptionPayments"),
  },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const payment = await ctx.db.get(args.subscriptionPaymentId);

    if (!payment || payment.ctId !== ctId) {
      throw new Error("Pagamento não encontrado.");
    }

    return {
      status: payment.status,
      mercadopagoStatus: payment.mercadopagoStatus ?? null,
      paidAt: payment.paidAt ?? null,
      expiresAt: payment.expiresAt,
    };
  },
});

// ---------------------------------------------------------------------------
// Mutations
// ---------------------------------------------------------------------------

/** Cancela um pagamento de upgrade pendente. */
export const cancelUpgradePayment = mutation({
  args: {
    token: v.string(),
    subscriptionPaymentId: v.id("platformSubscriptionPayments"),
  },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const payment = await ctx.db.get(args.subscriptionPaymentId);

    if (!payment || payment.ctId !== ctId) {
      throw new Error("Pagamento não encontrado.");
    }

    if (payment.status !== "pending") {
      throw new Error("Apenas pagamentos pendentes podem ser cancelados.");
    }

    await ctx.db.patch(args.subscriptionPaymentId, {
      status: "cancelled",
      updatedAt: Date.now(),
    });

    return { success: true };
  },
});

/** Interno: aplica o upgrade de plano após confirmação do pagamento. */
export const applyPlanUpgrade = internalMutation({
  args: {
    subscriptionPaymentId: v.id("platformSubscriptionPayments"),
    mercadopagoPaymentId: v.string(),
    mercadopagoStatus: v.string(),
  },
  handler: async (ctx, args) => {
    const payment = await ctx.db.get(args.subscriptionPaymentId);
    if (!payment) {
      console.error(`[PlatformSub] Pagamento ${args.subscriptionPaymentId} não encontrado.`);
      return { success: false };
    }

    if (payment.status === "paid") {
      console.log(`[PlatformSub] Pagamento ${args.subscriptionPaymentId} já foi processado.`);
      return { success: true, alreadyProcessed: true };
    }

    const now = Date.now();
    const renewalAt = now + 30 * 24 * 60 * 60 * 1000; // +30 dias

    // Atualiza o pagamento
    await ctx.db.patch(args.subscriptionPaymentId, {
      status: "paid",
      mercadopagoStatus: args.mercadopagoStatus,
      paidAt: now,
      updatedAt: now,
    });

    // Atualiza o CT com o novo plano
    await ctx.db.patch(payment.ctId, {
      fightflowPlanName: payment.planName,
      fightflowPlanStatus: "active",
      fightflowPlanRenewalAt: renewalAt,
      fightflowPlanStartedAt: payment.paidAt ?? now,
    });

    console.log(
      `[PlatformSub] CT ${payment.ctId} atualizado para plano ${payment.planName}.`,
    );
    return { success: true };
  },
});

/** Interno: retorna dados do pagamento para validação via webhook. */
export const getPaymentForWebhook = internalQuery({
  args: { mercadopagoPaymentId: v.string() },
  handler: async (ctx, args) => {
    return await ctx.db
      .query("platformSubscriptionPayments")
      .withIndex("by_mercadopago_payment", (q) =>
        q.eq("mercadopagoPaymentId", args.mercadopagoPaymentId),
      )
      .first();
  },
});

// ---------------------------------------------------------------------------
// Actions
// ---------------------------------------------------------------------------

/** Gera um QR Code Pix para upgrade de plano usando a conta MP da plataforma. */
export const createUpgradePixPayment = action({
  args: {
    token: v.string(),
    targetPlanName: v.union(
      v.literal("starter"),
      v.literal("growth"),
      v.literal("pro"),
      v.literal("elite"),
      v.literal("white-label"),
    ),
  },
  handler: async (ctx, args): Promise<{
    success: boolean;
    error?: string;
    subscriptionPaymentId?: string;
    amountCents?: number;
    mercadopagoPaymentId?: string;
    mercadopagoQrCode?: string;
    mercadopagoQrCodeBase64?: string;
    mercadopagoTicketUrl?: string;
  }> => {
    // Valida o CT
    const ctData = await ctx.runQuery(
      internal.platformSubscription.getCtForSubscriptionAction,
      { token: args.token },
    );

    if (!ctData) throw new Error("CT não encontrado.");

    const plan = PLATFORM_PLANS.find((p) => p.id === args.targetPlanName);
    if (!plan) throw new Error("Plano inválido.");

    // Cancela pagamentos pendentes anteriores (evita duplicidade)
    if (ctData.pendingPaymentId) {
      await ctx.runMutation(
        internal.platformSubscription.cancelPendingInternal,
        { subscriptionPaymentId: ctData.pendingPaymentId as any },
      );
    }

    // Obtém o access token da plataforma (não do CT)
    const platformAccessToken = process.env[PLATFORM_MP_ACCESS_TOKEN_ENV];
    if (!platformAccessToken) {
      throw new Error(
        "Conta Mercado Pago da plataforma não configurada. Entre em contato com o suporte FightFlow.",
      );
    }

    const now = Date.now();
    const idempotencyKey = `platform_sub_${ctData.ctId}_${args.targetPlanName}_${now}`;

    // Gera o PIX via Mercado Pago
    const mpResult = await createPlatformPixPayment({
      accessToken: platformAccessToken,
      amountCents: plan.amountCents,
      planName: plan.name,
      ctName: ctData.ctName,
      idempotencyKey,
    });

    if (!mpResult.success || !mpResult.mercadopagoPaymentId) {
      return {
        success: false,
        error: mpResult.error ?? "Erro ao gerar PIX. Tente novamente.",
      };
    }

    // Salva o pagamento pendente no banco
    const subPaymentId = await ctx.runMutation(
      internal.platformSubscription.createPendingPayment,
      {
        ctId: ctData.ctId as any,
        planName: args.targetPlanName,
        amountCents: plan.amountCents,
        mercadopagoPaymentId: mpResult.mercadopagoPaymentId,
        mercadopagoStatus: mpResult.mercadopagoStatus ?? "pending",
        mercadopagoQrCode: mpResult.mercadopagoQrCode,
        mercadopagoQrCodeBase64: mpResult.mercadopagoQrCodeBase64,
        mercadopagoTicketUrl: mpResult.mercadopagoTicketUrl,
        expiresAt: now + PIX_EXPIRY_MS,
      },
    );

    return {
      success: true,
      subscriptionPaymentId: subPaymentId,
      amountCents: plan.amountCents,
      mercadopagoPaymentId: mpResult.mercadopagoPaymentId,
      mercadopagoQrCode: mpResult.mercadopagoQrCode,
      mercadopagoQrCodeBase64: mpResult.mercadopagoQrCodeBase64,
      mercadopagoTicketUrl: mpResult.mercadopagoTicketUrl,
    };
  },
});

/** Verifica o status do pagamento diretamente no Mercado Pago (usado no polling). */
export const checkUpgradePaymentStatus = action({
  args: {
    token: v.string(),
    subscriptionPaymentId: v.id("platformSubscriptionPayments"),
  },
  handler: async (ctx, args): Promise<{
    convexStatus: string;
    mercadopagoStatus?: string;
    isPaid: boolean;
  }> => {
    const ctData = await ctx.runQuery(
      internal.platformSubscription.getCtForSubscriptionAction,
      { token: args.token },
    );
    if (!ctData) throw new Error("CT não encontrado.");

    const payment = await ctx.runQuery(
      internal.platformSubscription.getPaymentInternal,
      { subscriptionPaymentId: args.subscriptionPaymentId },
    );

    if (!payment || payment.ctId !== ctData.ctId) {
      throw new Error("Pagamento não encontrado.");
    }

    if (payment.status === "paid") {
      return { convexStatus: "paid", mercadopagoStatus: "approved", isPaid: true };
    }

    if (!payment.mercadopagoPaymentId) {
      return { convexStatus: payment.status, isPaid: false };
    }

    const platformAccessToken = process.env[PLATFORM_MP_ACCESS_TOKEN_ENV];
    if (!platformAccessToken) {
      return { convexStatus: payment.status, isPaid: false };
    }

    try {
      const response = await fetch(
        `https://api.mercadopago.com/v1/payments/${payment.mercadopagoPaymentId}`,
        {
          headers: { Authorization: `Bearer ${platformAccessToken}` },
        },
      );

      if (!response.ok) {
        return { convexStatus: payment.status, isPaid: false };
      }

      const mpData = await response.json() as any;
      const mpStatus: string = mpData.status;

      if (mpStatus === "approved" && payment.status !== "paid") {
        // Aplica o upgrade!
        await ctx.runMutation(internal.platformSubscription.applyPlanUpgrade, {
          subscriptionPaymentId: args.subscriptionPaymentId,
          mercadopagoPaymentId: payment.mercadopagoPaymentId,
          mercadopagoStatus: mpStatus,
        });
        return { convexStatus: "paid", mercadopagoStatus: mpStatus, isPaid: true };
      }

      return { convexStatus: payment.status, mercadopagoStatus: mpStatus, isPaid: false };
    } catch {
      return { convexStatus: payment.status, isPaid: false };
    }
  },
});

// ---------------------------------------------------------------------------
// Helpers internos (internalQuery / internalMutation auxiliares)
// ---------------------------------------------------------------------------

export const getCtForSubscriptionAction = internalQuery({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const ct = await ctx.db.get(ctId);
    if (!ct) return null;

    const pendingPayment = await ctx.db
      .query("platformSubscriptionPayments")
      .withIndex("by_ct_status", (q) =>
        q.eq("ctId", ctId).eq("status", "pending"),
      )
      .order("desc")
      .first();

    return {
      ctId: ctId as string,
      ctName: ct.name,
      pendingPaymentId: pendingPayment?._id as string | undefined,
    };
  },
});

export const getPaymentInternal = internalQuery({
  args: { subscriptionPaymentId: v.id("platformSubscriptionPayments") },
  handler: async (ctx, args) => {
    return await ctx.db.get(args.subscriptionPaymentId);
  },
});

export const createPendingPayment = internalMutation({
  args: {
    ctId: v.id("cts"),
    planName: v.union(
      v.literal("starter"),
      v.literal("growth"),
      v.literal("pro"),
      v.literal("elite"),
      v.literal("white-label"),
    ),
    amountCents: v.number(),
    mercadopagoPaymentId: v.string(),
    mercadopagoStatus: v.string(),
    mercadopagoQrCode: v.optional(v.string()),
    mercadopagoQrCodeBase64: v.optional(v.string()),
    mercadopagoTicketUrl: v.optional(v.string()),
    expiresAt: v.number(),
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    const id = await ctx.db.insert("platformSubscriptionPayments", {
      ctId: args.ctId,
      planName: args.planName,
      amountCents: args.amountCents,
      status: "pending",
      mercadopagoPaymentId: args.mercadopagoPaymentId,
      mercadopagoStatus: args.mercadopagoStatus,
      mercadopagoQrCode: args.mercadopagoQrCode,
      mercadopagoQrCodeBase64: args.mercadopagoQrCodeBase64,
      mercadopagoTicketUrl: args.mercadopagoTicketUrl,
      expiresAt: args.expiresAt,
      createdAt: now,
      updatedAt: now,
    });
    return id as string;
  },
});

export const cancelPendingInternal = internalMutation({
  args: { subscriptionPaymentId: v.id("platformSubscriptionPayments") },
  handler: async (ctx, args) => {
    await ctx.db.patch(args.subscriptionPaymentId, {
      status: "cancelled",
      updatedAt: Date.now(),
    });
  },
});
