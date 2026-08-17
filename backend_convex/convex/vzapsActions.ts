import { v } from "convex/values";
import { action, internalAction } from "./_generated/server";
import { internal } from "./_generated/api";
import { formatReferenceMonthLabel } from "./lib/billingReminders";

// Helper function to normalize Brazilian phone numbers for WhatsApp routing (stripping 9th digit for non-SP/RJ/ES DDDs)
function normalizePhoneForVzaps(phone: string): string {
  let digits = phone.replace(/\D/g, "");
  if (!digits) return phone;

  // Se já tiver DDI 55
  if (digits.startsWith("55") && digits.length === 13) {
    const ddd = parseInt(digits.slice(2, 4));
    const keepNine = (ddd >= 11 && ddd <= 19) || ddd === 21 || ddd === 22 || ddd === 24 || ddd === 27 || ddd === 28;
    if (!keepNine) {
      digits = digits.slice(0, 4) + digits.slice(5);
    }
  } else if (!digits.startsWith("55")) {
    if (digits.length === 11) {
      const ddd = parseInt(digits.slice(0, 2));
      const keepNine = (ddd >= 11 && ddd <= 19) || ddd === 21 || ddd === 22 || ddd === 24 || ddd === 27 || ddd === 28;
      if (!keepNine) {
        digits = digits.slice(0, 2) + digits.slice(3);
      }
      digits = "55" + digits;
    } else if (digits.length === 10) {
      digits = "55" + digits;
    }
  }

  return digits;
}

// Helper function to handle auth & sending message using VZaps REST API
async function sendVzapsMessage(
  instanceId: string,
  instanceToken: string,
  clientToken: string,
  clientSecret: string,
  phone: string,
  message: string
): Promise<void> {
  // Step 1: Exchange client credentials for a JWT token
  const authRes = await fetch("https://api.vzaps.com/token", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      client_token: clientToken,
      client_secret: clientSecret,
    }),
  });

  if (!authRes.ok) {
    const errorText = await authRes.text();
    throw new Error(`Autenticação VZaps falhou (${authRes.status}): ${errorText}`);
  }

  const authData = (await authRes.json()) as { token?: string; accessToken?: string; access_token?: string };
  const token = authData.token || authData.accessToken || authData.access_token;
  if (!token) {
    throw new Error("Resposta de autenticação do VZaps não retornou um token.");
  }

  // Step 2: Send the text message via WhatsApp
  const sendRes = await fetch(`https://api.vzaps.com/instances/${instanceId}/chat/send/text`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "Authorization": `Bearer ${token}`,
      "X-Instance-Token": instanceToken,
    },
    body: JSON.stringify({
      phone,
      message,
    }),
  });

  const sendData = (await sendRes.json()) as { success?: boolean; code?: number; error?: string; message?: string };
  console.log(`[VZaps API] Response for ${phone}:`, JSON.stringify(sendData));

  if (!sendRes.ok || sendData.success === false || (sendData.code && sendData.code !== 200)) {
    const errorMsg = sendData.error || sendData.message || JSON.stringify(sendData);
    throw new Error(`Envio de mensagem VZaps falhou (Status: ${sendRes.status}): ${errorMsg}`);
  }
}

/**
 * Action interna para envio agendado de mensagens de cobrança via WhatsApp
 */
export const deliverWhatsapp = internalAction({
  args: {
    ctId: v.id("cts"),
    phone: v.string(),
    message: v.string(),
    paymentId: v.optional(v.id("payments")),
    logId: v.optional(v.id("billingReminderLogs")),
  },
  handler: async (ctx, args) => {
    // 1. Buscar a configuração do CT
    const ct = await ctx.runQuery(internal.cts.getInternalCT, { id: args.ctId });
    if (!ct) {
      console.error(`[VZaps] CT ${args.ctId} não encontrado.`);
      return;
    }
    if (!ct.vzapsEnabled) {
      console.log(`[VZaps] Envio desativado para o CT ${ct.name}.`);
      return;
    }

    const instanceId = process.env.VZAPS_INSTANCE_ID;
    const instanceToken = process.env.VZAPS_INSTANCE_TOKEN;
    const clientToken = process.env.VZAPS_CLIENT_TOKEN;
    const clientSecret = process.env.VZAPS_CLIENT_SECRET;

    if (!instanceId || !instanceToken || !clientToken || !clientSecret) {
      console.warn(`[VZaps] Credenciais globais do VZaps não configuradas no servidor.`);
      return;
    }

    let finalMessage = args.message;
    let linkAppended = false;

    // Se houver paymentId e Mercado Pago estiver configurado no CT, tentamos obter ou gerar o link
    if (args.paymentId && ct.mercadopagoAccessToken) {
      try {
        const mpResult = await ctx.runAction(internal.mercadopago.preparePixPaymentInternalAction, {
          paymentId: args.paymentId,
        });
        if (mpResult && mpResult.isDynamic && mpResult.mercadopagoTicketUrl) {
          const ticketUrl: string = mpResult.mercadopagoTicketUrl;
          if (finalMessage.includes("{link}")) {
            // O admin posicionou o link manualmente no template
            finalMessage = finalMessage.replace(/\{link\}/gi, ticketUrl);
            linkAppended = true;
          } else {
            // Comportamento padrão: adiciona o link ao final
            finalMessage += `\n\nVocê também pode realizar o pagamento diretamente por este link do Mercado Pago:\n${ticketUrl}`;
            linkAppended = true;
          }
        }
      } catch (err) {
        console.error(`[VZaps] Erro ao obter link de pagamento para o paymentId ${args.paymentId}:`, err);
      }
    }

    // Remove placeholder {link} residual caso MP não esteja configurado
    if (!linkAppended && finalMessage.includes("{link}")) {
      finalMessage = finalMessage.replace(/\{link\}/gi, "").replace(/\n\n$/, "").trim();
    }

    const sanitizedPhone = normalizePhoneForVzaps(args.phone);

    try {
      await sendVzapsMessage(
        instanceId,
        instanceToken,
        clientToken,
        clientSecret,
        sanitizedPhone,
        finalMessage
      );
      console.log(`[VZaps] WhatsApp enviado com sucesso para ${sanitizedPhone} (CT: ${ct.name})`);

      // 4. Atualizar o log se logId foi fornecido
      if (args.logId) {
        await ctx.runMutation(internal.notifications.markWhatsappAsSent, {
          logId: args.logId,
        });
      }
    } catch (err: any) {
      console.error(`[VZaps] Erro ao enviar para ${sanitizedPhone} (CT: ${ct.name}):`, err);
    }
  },
});

/**
 * Action pública para testar credenciais e envio de mensagem a partir da tela de configurações
 */
export const sendTestWhatsappMessage = action({
  args: {
    token: v.string(),
    instanceId: v.optional(v.string()),
    instanceToken: v.optional(v.string()),
    clientToken: v.optional(v.string()),
    clientSecret: v.optional(v.string()),
    phone: v.string(),
    message: v.string(),
  },
  returns: v.object({
    success: v.boolean(),
    error: v.optional(v.string()),
  }),
  handler: async (ctx, args) => {
    try {
      // 1. Validar acesso do usuário ao CT
      const ctId = await ctx.runQuery(internal.cts.getInternalCTByToken, { token: args.token });
      if (!ctId) {
        return { success: false, error: "Acesso não autorizado ou token inválido." };
      }

      const ct = await ctx.runQuery(internal.cts.getInternalCT, { id: ctId });
      if (!ct) {
        return { success: false, error: "CT não encontrado." };
      }

      // 2. Usar credenciais globais das variáveis de ambiente
      const instanceId = process.env.VZAPS_INSTANCE_ID;
      const instanceToken = process.env.VZAPS_INSTANCE_TOKEN;
      const clientToken = process.env.VZAPS_CLIENT_TOKEN;
      const clientSecret = process.env.VZAPS_CLIENT_SECRET;
      const trimmedPhone = args.phone.replace(/\D/g, "");

      if (!instanceId || !instanceToken || !clientToken || !clientSecret) {
        return { success: false, error: "Credenciais globais do VZaps não configuradas no servidor." };
      }

      if (!trimmedPhone) {
        return { success: false, error: "Telefone de teste inválido." };
      }

      const sanitizedPhone = normalizePhoneForVzaps(trimmedPhone);

      await sendVzapsMessage(
        instanceId,
        instanceToken,
        clientToken,
        clientSecret,
        sanitizedPhone,
        args.message
      );

      return { success: true };
    } catch (err: any) {
      console.error("[VZaps Teste] Falha no teste de envio de mensagem:", err);
      return { success: false, error: err.message || String(err) };
    }
  },
});

/**
 * Retorna os dados formatados (número e mensagem) para envio manual via WhatsApp (wa.me)
 */
export const getManualMessageForStudent = action({
  args: {
    token: v.string(),
    studentId: v.id("members"),
    paymentId: v.id("payments"),
    kind: v.union(v.literal("student_late"), v.literal("student_pending")),
  },
  returns: v.object({
    phone: v.string(),
    message: v.string(),
  }),
  handler: async (ctx, args) => {
    // 1. Validar acesso do usuário ao CT
    const ctId = await ctx.runQuery(internal.cts.getInternalCTByToken, { token: args.token });
    if (!ctId) {
      throw new Error("Acesso não autorizado ou token inválido.");
    }
    const ct = await ctx.runQuery(internal.cts.getInternalCT, { id: ctId });
    if (!ct) {
      throw new Error("CT não encontrado.");
    }

    // 2. Buscar o aluno e pagamento
    const student = await ctx.runQuery(internal.students.getInternalStudent, { id: args.studentId });
    if (!student) {
      throw new Error("Aluno não encontrado.");
    }
    const payment = await ctx.runQuery(internal.payments.getInternalPaymentById, { id: args.paymentId });
    if (!payment) {
      throw new Error("Pagamento não encontrado.");
    }

    // 3. Montar a mensagem padrão ou baseada no template
    let rawTemplate = "";
    let defaultMsg = "";
    if (args.kind === "student_late") {
      rawTemplate = ct.vzapsLateMessageTemplate || "";
      defaultMsg = "Atenção, {nome}! Sua mensalidade de {mes} está em atraso no {ct}. Por favor, acerte sua pendência pelo aplicativo ou procure a recepção.";
    } else {
      rawTemplate = ct.vzapsPendingMessageTemplate || "";
      defaultMsg = "Olá, {nome}! Sua mensalidade de {mes} está pendente no {ct}. Acesse o aplicativo do FightFlow para efetuar o pagamento.";
    }

    const monthLabel = formatReferenceMonthLabel(payment.referenceMonth);
    let finalMessage = rawTemplate.trim() ? rawTemplate.trim() : defaultMsg;
    finalMessage = finalMessage
      .replace(/\{nome\}/gi, student.name)
      .replace(/\{mes\}/gi, monthLabel)
      .replace(/\{ct\}/gi, ct.name);

    // 4. Se houver integração com Mercado Pago, gera o link Pix dinâmico
    let linkAppended = false;
    if (ct.mercadopagoAccessToken) {
      try {
        const mpResult = await ctx.runAction(internal.mercadopago.preparePixPaymentInternalAction, {
          paymentId: args.paymentId,
        });
        if (mpResult && mpResult.isDynamic && mpResult.mercadopagoTicketUrl) {
          const ticketUrl: string = mpResult.mercadopagoTicketUrl;
          if (finalMessage.includes("{link}")) {
            finalMessage = finalMessage.replace(/\{link\}/gi, ticketUrl);
            linkAppended = true;
          } else {
            finalMessage += `\n\nVocê também pode realizar o pagamento diretamente por este link do Mercado Pago:\n${ticketUrl}`;
            linkAppended = true;
          }
        }
      } catch (err) {
        console.error(`[VZaps Manual] Erro ao obter link de pagamento:`, err);
      }
    }

    // Remove placeholders residuais
    if (!linkAppended && finalMessage.includes("{link}")) {
      finalMessage = finalMessage.replace(/\{link\}/gi, "").replace(/\n\n$/, "").trim();
    }

    // Normaliza o telefone do aluno
    const sanitizedPhone = normalizePhoneForVzaps(student.phone || "");

    return {
      phone: sanitizedPhone,
      message: finalMessage,
    };
  },
});

