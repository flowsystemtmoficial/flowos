import { v } from "convex/values";
import { action, internalQuery } from "./_generated/server";
import { internal } from "./_generated/api";

export const getPaymentByMpId = internalQuery({
  args: { mercadopagoPaymentId: v.string() },
  handler: async (ctx, args) => {
    const payment = await ctx.db
      .query("payments")
      .withIndex("by_mercadopago_payment", (q) =>
        q.eq("mercadopagoPaymentId", args.mercadopagoPaymentId),
      )
      .first();

    if (!payment) return null;

    const ct = await ctx.db.get(payment.ctId);
    if (!ct) return null;

    return {
      paymentId: payment._id,
      paymentStatus: payment.status,
      accessToken: ct.mercadopagoAccessToken,
      expectedAmount: payment.expectedAmount,
    };
  },
});

export const verifyAndProcessPaymentAction = action({
  args: {
    mercadopagoPaymentId: v.string(),
  },
  returns: v.object({
    success: v.boolean(),
    status: v.optional(v.string()),
    error: v.optional(v.string()),
  }),
  handler: async (ctx, args): Promise<{ success: boolean; status?: string; error?: string }> => {
    try {
      const dbPayment = await ctx.runQuery(
        internal.mercadopagoWebhook.getPaymentByMpId,
        { mercadopagoPaymentId: args.mercadopagoPaymentId },
      );

      if (!dbPayment) {
        return {
          success: false,
          error: `Pagamento com ID do Mercado Pago ${args.mercadopagoPaymentId} não encontrado no banco de dados.`,
        };
      }

      if (dbPayment.paymentStatus === "paid") {
        return {
          success: true,
          status: "paid",
        };
      }

      if (!dbPayment.accessToken) {
        return {
          success: false,
          error: "Credenciais do Mercado Pago (access token) não configuradas para o CT deste pagamento.",
        };
      }

      const response = await fetch(
        `https://api.mercadopago.com/v1/payments/${args.mercadopagoPaymentId}`,
        {
          headers: {
            Authorization: `Bearer ${dbPayment.accessToken}`,
          },
        },
      );

      if (!response.ok) {
        const errorText = await response.text();
        return {
          success: false,
          error: `Erro ao buscar pagamento no Mercado Pago: HTTP ${response.status} - ${errorText}`,
        };
      }

      const mpData = await response.json();
      const status = mpData.status;
      const paidAmount = mpData.transaction_details?.net_received_amount || mpData.transaction_amount || dbPayment.expectedAmount;

      if (status === "approved") {
        await ctx.runMutation(internal.payments.handleMercadoPagoPaymentSucceeded, {
          paymentId: dbPayment.paymentId,
          mercadopagoPaymentId: args.mercadopagoPaymentId,
          paidAmount: paidAmount,
          status: status,
        });

        return {
          success: true,
          status: "paid",
        };
      } else {
        await ctx.runMutation(internal.mercadopago.saveMercadoPagoPaymentDetails, {
          paymentId: dbPayment.paymentId,
          mercadopagoPaymentId: args.mercadopagoPaymentId,
          mercadopagoStatus: status,
        });

        return {
          success: true,
          status: status,
        };
      }
    } catch (e: any) {
      return {
        success: false,
        error: e.message || "Erro desconhecido ao processar webhook.",
      };
    }
  },
});
