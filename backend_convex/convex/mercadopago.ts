import { v } from "convex/values";
import { action, internalQuery, internalMutation, internalAction } from "./_generated/server";
import { api, internal } from "./_generated/api";
import { validateCTAccess } from "./utils";

export const testConnection = action({
  args: {
    accessToken: v.string(),
  },
  returns: v.object({
    success: v.boolean(),
    username: v.optional(v.string()),
    error: v.optional(v.string()),
  }),
  handler: async (ctx, args) => {
    try {
      const response = await fetch("https://api.mercadopago.com/users/me", {
        headers: {
          Authorization: `Bearer ${args.accessToken}`,
        },
      });
      if (!response.ok) {
        const errText = await response.text();
        return {
          success: false,
          error: `Erro na API do Mercado Pago: ${response.status} ${response.statusText} - ${errText}`,
        };
      }
      const data = await response.json();
      return { success: true, username: data.nickname };
    } catch (e: any) {
      return { success: false, error: e.message || "Erro de rede desconhecido." };
    }
  },
});

export const getPaymentDetailsForAction = internalQuery({
  args: {
    paymentId: v.id("payments"),
    token: v.string(),
  },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const payment = await ctx.db.get(args.paymentId);
    if (!payment || payment.ctId !== ctId) {
      throw new Error("Cobrança não encontrada.");
    }

    const ct = await ctx.db.get(ctId);
    if (!ct) {
      throw new Error("CT não encontrado.");
    }

    const accessToken = ct.mercadopagoAccessToken;
    if (!accessToken) {
      return {
        hasMpConfig: false,
        paymentDetails: null,
      };
    }

    let payerEmail = "contato@fightflow.com.br";
    let payerFirstName = "Aluno";
    let payerLastName = "FightFlow";

    if (payment.memberId) {
      const member = await ctx.db.get(payment.memberId);
      if (member) {
        const nameParts = (member.name || "").trim().split(/\s+/);
        payerFirstName = nameParts[0] || payerFirstName;
        payerLastName = nameParts.slice(1).join(" ") || payerLastName;
        payerEmail = member.email || payerEmail;
      }
    } else if (payment.studentId) {
      const student = await ctx.db.get(payment.studentId);
      if (student) {
        payerFirstName = student.name || payerFirstName;
        payerLastName = "";
        payerEmail = student.email || payerEmail;
      }
    }

    let description = `Mensalidade - Ref: ${payment.referenceMonth}`;
    if (payment.type === "store") {
      const order = await ctx.db
        .query("storeOrders")
        .withIndex("by_payment", (q: any) => q.eq("paymentId", payment._id))
        .first();
      if (order) {
        description = `Lojinha CT - Pedido #${order._id.substring(0, 8)}`;
      } else {
        description = "Lojinha CT - Venda";
      }
    }

    const existingMp = payment.mercadopagoPaymentId ? {
      mercadopagoPaymentId: payment.mercadopagoPaymentId,
      mercadopagoQrCode: payment.mercadopagoQrCode,
      mercadopagoQrCodeBase64: payment.mercadopagoQrCodeBase64,
      mercadopagoTicketUrl: payment.mercadopagoTicketUrl,
      mercadopagoStatus: payment.mercadopagoStatus,
      updatedAt: payment.updatedAt,
    } : null;

    return {
      hasMpConfig: true,
      accessToken,
      existingMp,
      paymentDetails: {
        expectedAmount: payment.expectedAmount,
        description,
        payerEmail,
        payerFirstName,
        payerLastName,
      },
    };
  },
});

export const getPaymentDetailsInternal = internalQuery({
  args: {
    paymentId: v.id("payments"),
  },
  handler: async (ctx, args): Promise<any> => {
    const payment = await ctx.db.get(args.paymentId);
    if (!payment) {
      throw new Error("Cobrança não encontrada.");
    }

    const ct = await ctx.db.get(payment.ctId);
    if (!ct) {
      throw new Error("CT não encontrado.");
    }

    const accessToken = ct.mercadopagoAccessToken;
    if (!accessToken) {
      return {
        hasMpConfig: false,
        paymentDetails: null,
      };
    }

    let payerEmail = "contato@fightflow.com.br";
    let payerFirstName = "Aluno";
    let payerLastName = "FightFlow";

    if (payment.memberId) {
      const member = await ctx.db.get(payment.memberId);
      if (member) {
        const nameParts = (member.name || "").trim().split(/\s+/);
        payerFirstName = nameParts[0] || payerFirstName;
        payerLastName = nameParts.slice(1).join(" ") || payerLastName;
        payerEmail = member.email || payerEmail;
      }
    } else if (payment.studentId) {
      const student = await ctx.db.get(payment.studentId);
      if (student) {
        payerFirstName = student.name || payerFirstName;
        payerLastName = "";
        payerEmail = student.email || payerEmail;
      }
    }

    const description = `Mensalidade - Ref: ${payment.referenceMonth}`;

    const existingMp = payment.mercadopagoPaymentId ? {
      mercadopagoPaymentId: payment.mercadopagoPaymentId,
      mercadopagoQrCode: payment.mercadopagoQrCode,
      mercadopagoQrCodeBase64: payment.mercadopagoQrCodeBase64,
      mercadopagoTicketUrl: payment.mercadopagoTicketUrl,
      mercadopagoStatus: payment.mercadopagoStatus,
      updatedAt: payment.updatedAt,
    } : null;

    return {
      hasMpConfig: true,
      accessToken,
      existingMp,
      paymentDetails: {
        expectedAmount: payment.expectedAmount,
        description,
        payerEmail,
        payerFirstName,
        payerLastName,
      },
    };
  },
});

export const saveMercadoPagoPaymentDetails = internalMutation({
  args: {
    paymentId: v.id("payments"),
    mercadopagoPaymentId: v.string(),
    mercadopagoStatus: v.string(),
    mercadopagoQrCode: v.optional(v.string()),
    mercadopagoQrCodeBase64: v.optional(v.string()),
    mercadopagoTicketUrl: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const { paymentId, ...details } = args;
    await ctx.db.patch(paymentId, {
      paymentMethod: "pix",
      ...details,
      updatedAt: Date.now(),
    });
  },
});

export const preparePixPayment = action({
  args: {
    token: v.string(),
    paymentId: v.id("payments"),
  },
  handler: async (ctx, args): Promise<any> => {
    const detailsResult = await ctx.runQuery(internal.mercadopago.getPaymentDetailsForAction, {
      paymentId: args.paymentId,
      token: args.token,
    });

    if (!detailsResult.hasMpConfig || !detailsResult.accessToken || !detailsResult.paymentDetails) {
      const staticPix = await ctx.runMutation(api.payments.prepareStaticPixForPayment, {
        token: args.token,
        paymentId: args.paymentId,
      });
      return {
        isDynamic: false,
        ...staticPix,
      };
    }

    const isExpired = detailsResult.existingMp && (
      detailsResult.existingMp.mercadopagoStatus === "cancelled" ||
      (detailsResult.existingMp.updatedAt && Date.now() - detailsResult.existingMp.updatedAt > 23 * 60 * 60 * 1000)
    );

    if (detailsResult.existingMp && detailsResult.existingMp.mercadopagoQrCode && !isExpired) {
      return {
        isDynamic: true,
        paymentId: args.paymentId,
        amount: detailsResult.paymentDetails.expectedAmount,
        mercadopagoPaymentId: detailsResult.existingMp.mercadopagoPaymentId,
        mercadopagoStatus: detailsResult.existingMp.mercadopagoStatus,
        mercadopagoQrCode: detailsResult.existingMp.mercadopagoQrCode,
        mercadopagoQrCodeBase64: detailsResult.existingMp.mercadopagoQrCodeBase64,
        mercadopagoTicketUrl: detailsResult.existingMp.mercadopagoTicketUrl,
      };
    }

    const mpDetails = detailsResult.paymentDetails;
    const mpResponse = await createPixPaymentHelper({
      accessToken: detailsResult.accessToken,
      expectedAmount: mpDetails.expectedAmount,
      paymentId: isExpired ? `${args.paymentId}_${Date.now()}` : args.paymentId,
      description: mpDetails.description,
      payerEmail: mpDetails.payerEmail,
      payerFirstName: mpDetails.payerFirstName,
      payerLastName: mpDetails.payerLastName,
    });

    if (!mpResponse.success) {
      const staticPix = await ctx.runMutation(api.payments.prepareStaticPixForPayment, {
        token: args.token,
        paymentId: args.paymentId,
      });
      return {
        isDynamic: false,
        error: `Falha no Mercado Pago (${mpResponse.error}). Usando Pix manual.`,
        ...staticPix,
      };
    }

    await ctx.runMutation(internal.mercadopago.saveMercadoPagoPaymentDetails, {
      paymentId: args.paymentId,
      mercadopagoPaymentId: mpResponse.mercadopagoPaymentId!,
      mercadopagoStatus: mpResponse.mercadopagoStatus!,
      mercadopagoQrCode: mpResponse.mercadopagoQrCode,
      mercadopagoQrCodeBase64: mpResponse.mercadopagoQrCodeBase64,
      mercadopagoTicketUrl: mpResponse.mercadopagoTicketUrl,
    });

    return {
      isDynamic: true,
      paymentId: args.paymentId,
      amount: mpDetails.expectedAmount,
      mercadopagoPaymentId: mpResponse.mercadopagoPaymentId,
      mercadopagoStatus: mpResponse.mercadopagoStatus,
      mercadopagoQrCode: mpResponse.mercadopagoQrCode,
      mercadopagoQrCodeBase64: mpResponse.mercadopagoQrCodeBase64,
      mercadopagoTicketUrl: mpResponse.mercadopagoTicketUrl,
    };
  },
});

export const preparePixPaymentInternalAction = internalAction({
  args: {
    paymentId: v.id("payments"),
  },
  handler: async (ctx, args): Promise<any> => {
    const detailsResult = await ctx.runQuery(internal.mercadopago.getPaymentDetailsInternal, {
      paymentId: args.paymentId,
    });

    if (!detailsResult.hasMpConfig || !detailsResult.accessToken || !detailsResult.paymentDetails) {
      return {
        isDynamic: false,
      };
    }

    const isExpired = detailsResult.existingMp && (
      detailsResult.existingMp.mercadopagoStatus === "cancelled" ||
      (detailsResult.existingMp.updatedAt && Date.now() - detailsResult.existingMp.updatedAt > 23 * 60 * 60 * 1000)
    );

    if (detailsResult.existingMp && detailsResult.existingMp.mercadopagoQrCode && !isExpired) {
      return {
        isDynamic: true,
        mercadopagoTicketUrl: detailsResult.existingMp.mercadopagoTicketUrl,
      };
    }

    const mpDetails = detailsResult.paymentDetails;
    const mpResponse = await createPixPaymentHelper({
      accessToken: detailsResult.accessToken,
      expectedAmount: mpDetails.expectedAmount,
      paymentId: isExpired ? `${args.paymentId}_${Date.now()}` : args.paymentId,
      description: mpDetails.description,
      payerEmail: mpDetails.payerEmail,
      payerFirstName: mpDetails.payerFirstName,
      payerLastName: mpDetails.payerLastName,
    });

    if (!mpResponse.success) {
      return {
        isDynamic: false,
        error: mpResponse.error,
      };
    }

    await ctx.runMutation(internal.mercadopago.saveMercadoPagoPaymentDetails, {
      paymentId: args.paymentId,
      mercadopagoPaymentId: mpResponse.mercadopagoPaymentId!,
      mercadopagoStatus: mpResponse.mercadopagoStatus!,
      mercadopagoQrCode: mpResponse.mercadopagoQrCode,
      mercadopagoQrCodeBase64: mpResponse.mercadopagoQrCodeBase64,
      mercadopagoTicketUrl: mpResponse.mercadopagoTicketUrl,
    });

    return {
      isDynamic: true,
      mercadopagoTicketUrl: mpResponse.mercadopagoTicketUrl,
    };
  },
});

async function createPixPaymentHelper(args: {
  accessToken: string;
  expectedAmount: number;
  paymentId: string;
  description: string;
  payerEmail: string;
  payerFirstName: string;
  payerLastName: string;
}) {
  try {
    const response = await fetch("https://api.mercadopago.com/v1/payments", {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${args.accessToken}`,
        "Content-Type": "application/json",
        "X-Idempotency-Key": args.paymentId,
      },
      body: JSON.stringify({
        transaction_amount: args.expectedAmount,
        description: args.description,
        payment_method_id: "pix",
        payer: {
          email: args.payerEmail,
          first_name: args.payerFirstName,
          last_name: args.payerLastName || "Sobrenome",
        },
      }),
    });

    if (!response.ok) {
      const errData = await response.json().catch(() => ({}));
      return {
        success: false,
        error: errData.message || `HTTP ${response.status}`,
      };
    }

    const data = await response.json();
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

export const getCTAccessTokenForAction = internalQuery({
  args: {
    token: v.string(),
  },
  handler: async (ctx, args): Promise<{ accessToken?: string }> => {
    const ctId = await validateCTAccess(ctx, args.token);
    const ct = await ctx.db.get(ctId);
    if (!ct) {
      throw new Error("CT não encontrado.");
    }
    return {
      accessToken: ct.mercadopagoAccessToken,
    };
  },
});

export const createTestPixPayment = action({
  args: {
    token: v.string(),
  },
  returns: v.object({
    success: v.boolean(),
    error: v.optional(v.string()),
    mercadopagoPaymentId: v.optional(v.string()),
    mercadopagoStatus: v.optional(v.string()),
    mercadopagoQrCode: v.optional(v.string()),
    mercadopagoQrCodeBase64: v.optional(v.string()),
    mercadopagoTicketUrl: v.optional(v.string()),
  }),
  handler: async (ctx, args): Promise<{
    success: boolean;
    error?: string;
    mercadopagoPaymentId?: string;
    mercadopagoStatus?: string;
    mercadopagoQrCode?: string;
    mercadopagoQrCodeBase64?: string;
    mercadopagoTicketUrl?: string;
  }> => {
    const result = await ctx.runQuery(internal.mercadopago.getCTAccessTokenForAction, {
      token: args.token,
    });

    if (!result.accessToken) {
      throw new Error("Mercado Pago não configurado. Por favor, conecte a sua conta primeiro.");
    }

    const testPaymentId = `test_mp_${Date.now()}`;
    return await createPixPaymentHelper({
      accessToken: result.accessToken,
      expectedAmount: 1.00,
      paymentId: testPaymentId,
      description: "Teste de Integração FightFlow - R$ 1,00",
      payerEmail: "aluno-teste@fightflow.com.br",
      payerFirstName: "Aluno",
      payerLastName: "Teste MP",
    });
  },
});



export const handleOAuthCallbackAction = action({
  args: {
    code: v.string(),
    state: v.string(),
    redirectUri: v.string(),
  },
  returns: v.object({
    success: v.boolean(),
    error: v.optional(v.string()),
  }),
  handler: async (ctx, args) => {
    try {
      const clientId = process.env.MERCADOPAGO_CLIENT_ID;
      const clientSecret = process.env.MERCADOPAGO_CLIENT_SECRET;

      if (!clientId || !clientSecret) {
        throw new Error("MERCADOPAGO_CLIENT_ID ou MERCADOPAGO_CLIENT_SECRET não configurados no servidor.");
      }

      const response = await fetch("https://api.mercadopago.com/oauth/token", {
        method: "POST",
        headers: {
          "Content-Type": "application/x-www-form-urlencoded",
        },
        body: new URLSearchParams({
          client_id: clientId,
          client_secret: clientSecret,
          grant_type: "authorization_code",
          code: args.code,
          redirect_uri: args.redirectUri,
        }).toString(),
      });

      if (!response.ok) {
        const errText = await response.text();
        throw new Error(`Erro na troca de token do Mercado Pago: ${response.status} - ${errText}`);
      }

      const data = await response.json();
      if (!data.access_token) {
        throw new Error("Access Token não retornado pelo Mercado Pago.");
      }

      // Salva as credenciais do CT via internal mutation
      await ctx.runMutation(internal.cts.updateMercadoPagoCredentialsFromOAuth, {
        ctId: args.state as any,
        accessToken: data.access_token,
        publicKey: data.public_key || "", // Caso não venha, passa vazio, mas normalmente vem no MP
        mercadopagoUserId: data.user_id,
        mercadopagoRefreshToken: data.refresh_token,
      });

      return { success: true };
    } catch (e: any) {
      console.error("[OAuth MP Error]", e.message);
      return { success: false, error: e.message || "Erro desconhecido no OAuth." };
    }
  },
});

export const verifyPixKeyStatus = action({
  args: {
    token: v.string(),
  },
  returns: v.object({
    success: v.boolean(),
    hasPixKey: v.optional(v.boolean()),
    error: v.optional(v.string()),
  }),
  handler: async (ctx, args): Promise<{
    success: boolean;
    hasPixKey?: boolean;
    error?: string;
  }> => {
    const result = await ctx.runQuery(internal.mercadopago.getCTAccessTokenForAction, {
      token: args.token,
    });

    if (!result.accessToken) {
      return { success: false, error: "Mercado Pago não configurado. Por favor, conecte a sua conta primeiro." };
    }

    const testPaymentId = `test_val_${Date.now()}`;
    const mpResponse = await createPixPaymentHelper({
      accessToken: result.accessToken,
      expectedAmount: 1.00,
      paymentId: testPaymentId,
      description: "Verificacao de Chave Pix FightFlow",
      payerEmail: "aluno-teste@fightflow.com.br",
      payerFirstName: "Aluno",
      payerLastName: "Teste MP",
    });

    if (!mpResponse.success) {
      const errorMsg = mpResponse.error || "";
      if (errorMsg.includes("Collector user without key enabled for QR")) {
        return { success: true, hasPixKey: false };
      }
      return { success: false, error: errorMsg };
    }

    // Se teve sucesso, cancela o pagamento gerado para nao deixar pendente
    if (mpResponse.mercadopagoPaymentId) {
      try {
        await fetch(`https://api.mercadopago.com/v1/payments/${mpResponse.mercadopagoPaymentId}`, {
          method: "PUT",
          headers: {
            "Authorization": `Bearer ${result.accessToken}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            status: "cancelled",
          }),
        });
      } catch (e) {
        console.error("Erro ao cancelar pagamento de teste na verificacao:", e);
      }
    }

    return { success: true, hasPixKey: true };
  },
});

export const checkTestPixPaymentStatus = action({
  args: {
    token: v.string(),
    mercadopagoPaymentId: v.string(),
  },
  returns: v.object({
    success: v.boolean(),
    status: v.optional(v.string()),
    error: v.optional(v.string()),
  }),
  handler: async (ctx, args): Promise<{
    success: boolean;
    status?: string;
    error?: string;
  }> => {
    const result = await ctx.runQuery(internal.mercadopago.getCTAccessTokenForAction, {
      token: args.token,
    });

    if (!result.accessToken) {
      return { success: false, error: "Mercado Pago não configurado." };
    }

    try {
      const response = await fetch(
        `https://api.mercadopago.com/v1/payments/${args.mercadopagoPaymentId}`,
        {
          headers: {
            Authorization: `Bearer ${result.accessToken}`,
          },
        },
      );

      if (!response.ok) {
        const errorText = await response.text();
        return {
          success: false,
          error: `Erro ao buscar status do pagamento no Mercado Pago: HTTP ${response.status} - ${errorText}`,
        };
      }

      const mpData = await response.json();
      return {
        success: true,
        status: mpData.status,
      };
    } catch (e: any) {
      return { success: false, error: e.message || "Erro de rede ao verificar status." };
    }
  },
});

export const internalGetPaymentDetails = internalQuery({
  args: { paymentId: v.id("payments") },
  handler: async (ctx, args) => {
    const payment = await ctx.db.get(args.paymentId);
    if (!payment) throw new Error("Cobrança não encontrada.");

    const ct = await ctx.db.get(payment.ctId);
    if (!ct) throw new Error("CT não encontrado.");

    const accessToken = ct.mercadopagoAccessToken;
    if (!accessToken) {
      return {
        hasMpConfig: false,
        paymentDetails: null,
      };
    }

    let payerEmail = "contato@fightflow.com.br";
    let payerFirstName = "Inscrito";
    let payerLastName = "Evento";

    if (payment.studentId) {
      const student = await ctx.db.get(payment.studentId);
      if (student) {
        payerFirstName = student.name || payerFirstName;
        payerLastName = "";
        payerEmail = student.email || payerEmail;
      }
    } else if (payment.eventRegistrationId) {
      const reg = await ctx.db.get(payment.eventRegistrationId);
      if (reg) {
        if (reg.studentId) {
          const student = await ctx.db.get(reg.studentId);
          if (student) {
            payerFirstName = student.name || payerFirstName;
            payerLastName = "";
            payerEmail = student.email || payerEmail;
          }
        } else {
          payerFirstName = reg.guestName || payerFirstName;
          payerLastName = "";
          payerEmail = reg.guestEmail || payerEmail;
        }
      }
    }

    const event = payment.eventId ? await ctx.db.get(payment.eventId) : null;
    const description = event ? `Inscrição Evento: ${event.title}` : `Ref: Evento`;

    const existingMp = payment.mercadopagoPaymentId ? {
      mercadopagoPaymentId: payment.mercadopagoPaymentId,
      mercadopagoQrCode: payment.mercadopagoQrCode,
      mercadopagoQrCodeBase64: payment.mercadopagoQrCodeBase64,
      mercadopagoTicketUrl: payment.mercadopagoTicketUrl,
      mercadopagoStatus: payment.mercadopagoStatus,
      updatedAt: payment.updatedAt,
    } : null;

    return {
      hasMpConfig: true,
      accessToken,
      existingMp,
      paymentDetails: {
        expectedAmount: payment.expectedAmount,
        description,
        payerEmail,
        payerFirstName,
        payerLastName,
      },
      ctId: ct._id,
    };
  },
});

export const internalPreparePixPayment = action({
  args: {
    paymentId: v.id("payments"),
  },
  handler: async (ctx, args): Promise<any> => {
    const detailsResult = await ctx.runQuery(internal.mercadopago.internalGetPaymentDetails, {
      paymentId: args.paymentId,
    });

    if (!detailsResult.hasMpConfig || !detailsResult.accessToken || !detailsResult.paymentDetails) {
      const staticPix = await ctx.runMutation(internal.eventPayments.internalPrepareStaticPixForEventPayment, {
        paymentId: args.paymentId,
      });
      return {
        isDynamic: false,
        ...staticPix,
      };
    }

    const isExpired = detailsResult.existingMp && (
      detailsResult.existingMp.mercadopagoStatus === "cancelled" ||
      (detailsResult.existingMp.updatedAt && Date.now() - detailsResult.existingMp.updatedAt > 23 * 60 * 60 * 1000)
    );

    if (detailsResult.existingMp && detailsResult.existingMp.mercadopagoQrCode && !isExpired) {
      return {
        isDynamic: true,
        paymentId: args.paymentId,
        amount: detailsResult.paymentDetails.expectedAmount,
        mercadopagoPaymentId: detailsResult.existingMp.mercadopagoPaymentId,
        mercadopagoStatus: detailsResult.existingMp.mercadopagoStatus,
        mercadopagoQrCode: detailsResult.existingMp.mercadopagoQrCode,
        mercadopagoQrCodeBase64: detailsResult.existingMp.mercadopagoQrCodeBase64,
        mercadopagoTicketUrl: detailsResult.existingMp.mercadopagoTicketUrl,
      };
    }

    const mpDetails = detailsResult.paymentDetails;
    const mpResponse = await createPixPaymentHelper({
      accessToken: detailsResult.accessToken,
      expectedAmount: mpDetails.expectedAmount,
      paymentId: isExpired ? `${args.paymentId}_${Date.now()}` : args.paymentId,
      description: mpDetails.description,
      payerEmail: mpDetails.payerEmail,
      payerFirstName: mpDetails.payerFirstName,
      payerLastName: mpDetails.payerLastName,
    });

    if (!mpResponse.success) {
      const staticPix = await ctx.runMutation(internal.eventPayments.internalPrepareStaticPixForEventPayment, {
        paymentId: args.paymentId,
      });
      return {
        isDynamic: false,
        error: `Falha no Mercado Pago (${mpResponse.error}). Usando Pix manual.`,
        ...staticPix,
      };
    }

    await ctx.runMutation(internal.mercadopago.saveMercadoPagoPaymentDetails, {
      paymentId: args.paymentId,
      mercadopagoPaymentId: mpResponse.mercadopagoPaymentId!,
      mercadopagoStatus: mpResponse.mercadopagoStatus!,
      mercadopagoQrCode: mpResponse.mercadopagoQrCode,
      mercadopagoQrCodeBase64: mpResponse.mercadopagoQrCodeBase64,
      mercadopagoTicketUrl: mpResponse.mercadopagoTicketUrl,
    });

    return {
      isDynamic: true,
      paymentId: args.paymentId,
      amount: mpDetails.expectedAmount,
      mercadopagoPaymentId: mpResponse.mercadopagoPaymentId,
      mercadopagoStatus: mpResponse.mercadopagoStatus,
      mercadopagoQrCode: mpResponse.mercadopagoQrCode,
      mercadopagoQrCodeBase64: mpResponse.mercadopagoQrCodeBase64,
      mercadopagoTicketUrl: mpResponse.mercadopagoTicketUrl,
    };
  },
});

