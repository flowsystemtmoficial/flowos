import { Resend } from "resend";
import { v } from "convex/values";
import { internalAction, internalMutation, internalQuery } from "./_generated/server";
import { internal } from "./_generated/api";
import { z } from "zod";
import {
  DEFAULT_APP_URL,
  MAIN_DOMAIN,
  PLATFORM_NAME,
  SUPPORT_EMAIL,
} from "./lib/platform";

// --- ConfiguraÃ§Ã£o e InicializaÃ§Ã£o ---

const getResend = () => {
  const apiKey = process.env.RESEND_API_KEY;
  if (!apiKey) {
    console.error("[EmailService] ERRO: RESEND_API_KEY nÃ£o encontrada no ambiente do Convex.");
    throw new Error("RESEND_API_KEY nÃ£o estÃ¡ configurada no painel do Convex.");
  }
  // Log parcial da chave para debug seguro
  console.log(`[EmailService] Usando API Key iniciada em: ${apiKey.substring(0, 5)}...`);
  return new Resend(apiKey);
};

// --- ValidaÃ§Ã£o com Zod ---

const emailSchema = z.object({
  to: z.string().email("EndereÃ§o de email invÃ¡lido"),
  subject: z.string().min(1, "Assunto Ã© obrigatÃ³rio"),
  html: z.string().min(1, "Corpo do email (HTML) Ã© obrigatÃ³rio"),
  text: z.string().optional(), // VersÃ£o texto puro
  from: z.string().optional(),
  tags: z.array(z.object({ name: z.string(), value: z.string() })).optional(),
});

type EmailPayload = z.infer<typeof emailSchema>;

// --- LÃ³gica de Retries e SanitizaÃ§Ã£o ---

const sanitizeTagValue = (value: string) => {
  // Resend tags: ASCII letters, numbers, underscores, or dashes
  return value
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "") // Remove acentos
    .replace(/[^a-zA-Z0-9_-]/g, "_") // Substitui qualquer nÃ£o-ASCII por underscore
    .substring(0, 256); // Limite de tamanho se houver
};

const MAX_RETRIES = 3;
const INITIAL_BACKOFF = 1000; // 1 segundo

async function withRetry<T>(
  fn: () => Promise<T>,
  retries: number = MAX_RETRIES,
  delay: number = INITIAL_BACKOFF
): Promise<T> {
  try {
    return await fn();
  } catch (error: any) {
    // Se for erro de restriÃ§Ã£o de sandbox do Resend, nÃ£o adianta retentar
    const isSandboxError = error.message?.includes("You can only send testing emails to your own email address") ||
                          error.message?.includes("verify a domain");
    
    if (retries <= 0 || isSandboxError) {
      if (isSandboxError) {
        console.error("[EmailService] Erro de Sandbox detectado. Interrompendo retries.");
      }
      throw error;
    }
    
    console.warn(`Tentativa falhou. Retentando em ${delay}ms... (${retries} tentativas restantes)`);
    await new Promise((resolve) => setTimeout(resolve, delay));
    return withRetry(fn, retries - 1, delay * 2);
  }
}

// --- Rate Limiting ---

const RATE_LIMIT_WINDOW = 60 * 1000; // 1 minuto
const MAX_EMAILS_PER_WINDOW = 10; // Limite de 10 emails por minuto

// --- AÃ§Ã£o Interna para Envio de Email ---

export const sendEmail = internalAction({
  args: {
    to: v.string(),
    subject: v.string(),
    html: v.string(),
    text: v.optional(v.string()),
    from: v.optional(v.string()),
    identifier: v.optional(v.string()), // Chave para rate limit (ex: userId ou IP)
    tags: v.optional(v.array(v.object({ name: v.string(), value: v.string() }))),
  },
  handler: async (ctx, args): Promise<{ success: boolean; id?: string; error?: string }> => {
    // 1. ValidaÃ§Ã£o
    const validation = emailSchema.safeParse(args);
    if (!validation.success) {
      const errorMsg = validation.error.errors.map(e => e.message).join(", ");
      console.error(`[EmailService] Erro de validaÃ§Ã£o: ${errorMsg}`);
      throw new Error(`ValidaÃ§Ã£o falhou: ${errorMsg}`);
    }

    // Agora que o domÃ­nio estÃ¡ verificado, usamos o endereÃ§o oficial.
    const defaultFrom = `${PLATFORM_NAME} <noreply@corretorlink.com.br>`;
    const { to, subject, html, text, from = defaultFrom, tags } = validation.data;

    console.log(`[EmailService] Tentando enviar email para ${to} via Resend...`);

    // 2. Rate Limiting Check
    if (args.identifier) {
      const isAllowed = await ctx.runMutation(internal.emails.checkRateLimit, {
        key: `email_send:${args.identifier}`,
      });
      if (!isAllowed) {
        console.error(`[EmailService] Rate limit atingido para: ${args.identifier}`);
        throw new Error("Rate limit atingido. Tente novamente mais tarde.");
      }
    }

    const resend = getResend();

    try {
      // 3. Envio com Retry
      const result = await withRetry(async () => {
        const response = await resend.emails.send({
          from,
          to,
          subject,
          html,
          text,
          tags,
          headers: {
            "X-Entity-Ref-ID": `${Date.now()}-${to}`,
          },
        });

        if (response.error) {
          throw new Error(response.error.message);
        }

        return response.data;
      });

      console.log(`[EmailService] Email enviado com sucesso para ${to}. ID: ${result?.id}`);

      // 4. Log de Sucesso
      await ctx.runMutation(internal.emails.logEmail, {
        to,
        subject,
        status: "sent",
        resendId: result?.id || undefined,
      });

      return { success: true, id: result?.id };
    } catch (error: any) {
      let friendlyError = error.message;
      
      if (error.message?.includes("You can only send testing emails")) {
        friendlyError = "Resend em modo Sandbox: O domÃ­nio nÃ£o foi verificado. VocÃª sÃ³ pode enviar emails para fightflowoficial@gmail.com. Verifique seu domÃ­nio em resend.com/domains.";
        console.error(`[EmailService] ATENÃ‡ÃƒO: ${friendlyError}`);
      } else {
        console.error(`[EmailService] Erro ao enviar email para ${to}:`, error.message);
      }

      // 5. Log de Erro
      await ctx.runMutation(internal.emails.logEmail, {
        to,
        subject,
        status: "failed",
        error: friendlyError,
      });

      return { success: false, error: friendlyError };
    }
  },
});

// --- Mutations Internas para Logs e Rate Limit ---

export const logEmail = internalMutation({
  args: {
    to: v.string(),
    subject: v.string(),
    status: v.union(v.literal("sent"), v.literal("failed")),
    error: v.optional(v.string()),
    resendId: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await ctx.db.insert("emailLogs", {
      ...args,
      createdAt: Date.now(),
    });
  },
});

export const checkRateLimit = internalMutation({
  args: { key: v.string() },
  handler: async (ctx, args) => {
    const now = Date.now();
    const limit = await ctx.db
      .query("rateLimits")
      .withIndex("by_key", (q) => q.eq("key", args.key))
      .unique();

    if (!limit) {
      await ctx.db.insert("rateLimits", {
        key: args.key,
        count: 1,
        lastReset: now,
      });
      return true;
    }

    if (now - limit.lastReset > RATE_LIMIT_WINDOW) {
      // Reset window
      await ctx.db.patch(limit._id, {
        count: 1,
        lastReset: now,
      });
      return true;
    }

    if (limit.count >= MAX_EMAILS_PER_WINDOW) {
      return false;
    }

    await ctx.db.patch(limit._id, {
      count: limit.count + 1,
    });
    return true;
  },
});

// --- Exemplo de Template HTML (FunÃ§Ã£o Auxiliar) ---

export const getWelcomeTemplate = (name: string) => {
  const appUrl = process.env.APP_URL ?? DEFAULT_APP_URL;
  const dashboardUrl = `${appUrl.replace(/\/$/, "")}/`;

  const html = `
    <!DOCTYPE html>
    <html lang="pt-BR">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Bem-vindo ao ${PLATFORM_NAME}</title>
      <style>
        body { font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; line-height: 1.6; color: #1a1a1a; margin: 0; padding: 0; background-color: #f4f4f4; }
        .container { max-width: 600px; margin: 20px auto; background: #ffffff; border-radius: 12px; overflow: hidden; box-shadow: 0 4px 15px rgba(0,0,0,0.05); }
        .header { background: #050505; padding: 40px 20px; text-align: center; }
        .header h1 { color: #ffffff; margin: 0; font-size: 28px; letter-spacing: 1px; }
        .header span { color: #c9a84c; }
        .content { padding: 40px 30px; }
        .greeting { font-size: 22px; font-weight: bold; margin-bottom: 20px; color: #333; }
        .step-card { background: #f9f9f9; border-left: 4px solid #c9a84c; padding: 15px 20px; margin-bottom: 15px; border-radius: 0 8px 8px 0; }
        .step-title { font-weight: bold; color: #c9a84c; display: block; margin-bottom: 5px; }
        .cta-button { display: inline-block; background-color: #c9a84c; color: #ffffff !important; padding: 16px 32px; text-decoration: none; border-radius: 8px; font-weight: bold; margin: 30px 0; text-align: center; }
        .footer { padding: 30px; background: #f9f9f9; text-align: center; font-size: 13px; color: #888; border-top: 1px solid #eee; }
        .footer-links { margin-bottom: 15px; }
        .footer-links a { color: #c9a84c; text-decoration: none; margin: 0 10px; }
      </style>
    </head>
    <body>
      <div class="container">
        <div class="header">
          <h1>Corretor <span>4.0</span></h1>
        </div>
        <div class="content">
          <div class="greeting">OlÃ¡, ${name}!</div>
          <p>Seja muito bem-vindo ao <strong>${PLATFORM_NAME}</strong>! Sua conta foi ativada com sucesso e vocÃª jÃ¡ pode gerenciar sua imobiliÃ¡ria em um sÃ³ lugar.</p>
          
          <p>Preparamos alguns passos rÃ¡pidos para vocÃª comeÃ§ar:</p>
          
          <div class="step-card">
            <span class="step-title">1. Complete o perfil da imobiliÃ¡ria</span>
            Acesse as configuraÃ§Ãµes para personalizar nome, contato e identidade visual.
          </div>
          
          <div class="step-card">
            <span class="step-title">2. Cadastre seu primeiro imÃ³vel</span>
            Publique imÃ³veis no portal e comece a captar leads.
          </div>
          
          <div class="step-card">
            <span class="step-title">3. Configure o portal pÃºblico</span>
            Ative o site da imobiliÃ¡ria com busca de imÃ³veis e formulÃ¡rio de contato.
          </div>

          <div class="step-card">
            <span class="step-title">4. Convide sua equipe</span>
            Adicione corretores e organize visitas e negociaÃ§Ãµes no CRM.
          </div>

          <div style="text-align: center;">
            <a href="${dashboardUrl}" class="cta-button">ACESSAR MEU PAINEL</a>
          </div>

          <p>Se precisar de ajuda, fale com nosso suporte em <a href="mailto:${SUPPORT_EMAIL}" style="color: #c9a84c;">${SUPPORT_EMAIL}</a>.</p>
          
          <p>Bom trabalho e boas vendas!</p>
        </div>
        <div class="footer">
          <div class="footer-links">
            <a href="${appUrl}/termos">Termos de Uso</a> | 
            <a href="${appUrl}/privacidade">Privacidade</a>
          </div>
          <p>Â© ${new Date().getFullYear()} ${PLATFORM_NAME}. Todos os direitos reservados.<br>
          Esta Ã© uma mensagem automÃ¡tica de boas-vindas apÃ³s a ativaÃ§Ã£o de conta.<br>
          <a href="{{unsubscribe_url}}" style="color: #888;">Descadastrar-se</a></p>
        </div>
      </div>
    </body>
    </html>
  `;

  const text = `
OlÃ¡, ${name}!

Seja muito bem-vindo ao ${PLATFORM_NAME}! Sua conta foi ativada com sucesso.

PRÃ“XIMOS PASSOS:
1. Complete o perfil da imobiliÃ¡ria.
2. Cadastre seu primeiro imÃ³vel.
3. Configure o portal pÃºblico.
4. Convide corretores para sua equipe.

ACESSAR PAINEL: ${dashboardUrl}

SUPORTE: ${SUPPORT_EMAIL}

Â© ${new Date().getFullYear()} ${PLATFORM_NAME}. Todos os direitos reservados.
  `;

  return { html, text };
};

export const getInvitationTemplate = (inviteLink: string) => `
  <div style="font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; max-width: 600px; margin: 0 auto; border: 1px solid #eee; border-radius: 12px; overflow: hidden; box-shadow: 0 4px 15px rgba(0,0,0,0.05);">
    <div style="background: #050505; padding: 32px 20px; text-align: center;">
      <h1 style="color: #ffffff; margin: 0; font-size: 24px;">Corretor <span style="color: #c9a84c;">4.0</span></h1>
    </div>
    <div style="padding: 32px 24px;">
      <div style="text-align: center; margin-bottom: 20px;">
        <h2 style="color: #1a1a1a; margin-bottom: 10px; font-size: 22px;">VocÃª foi convidado!</h2>
        <p style="color: #666; font-size: 16px; line-height: 1.5;">VocÃª recebeu um convite para acessar o <strong>${PLATFORM_NAME}</strong> e configurar sua imobiliÃ¡ria.</p>
      </div>
      
      <div style="background-color: #f9f9f9; padding: 24px; border-radius: 8px; margin-bottom: 20px; text-align: center;">
        <p style="color: #333; margin-bottom: 20px;">Clique no botÃ£o abaixo para ativar sua conta e definir sua senha de acesso.</p>
        <a href="${inviteLink}" 
           style="background-color: #c9a84c; color: #fff; padding: 14px 28px; text-decoration: none; border-radius: 8px; font-weight: bold; display: inline-block;">
           Ativar minha conta
        </a>
      </div>

      <p style="color: #888; font-size: 14px; text-align: center;">
        Este link Ã© vÃ¡lido por <strong>24 horas</strong>.
      </p>
      
      <hr style="border: 0; border-top: 1px solid #eee; margin: 24px 0;" />
      
      <p style="color: #aaa; font-size: 12px; text-align: center; line-height: 1.6;">
        Se o botÃ£o acima nÃ£o funcionar, copie e cole o link abaixo no seu navegador:<br />
        <span style="word-break: break-all; color: #c9a84c;">${inviteLink}</span>
      </p>
    </div>
    <div style="padding: 20px; background: #f9f9f9; text-align: center; font-size: 12px; color: #888; border-top: 1px solid #eee;">
      Â© ${new Date().getFullYear()} ${PLATFORM_NAME}. Todos os direitos reservados.
    </div>
  </div>
`;
