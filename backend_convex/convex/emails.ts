import { Resend } from "resend";
import { v } from "convex/values";
import { internalAction, internalMutation, internalQuery } from "./_generated/server";
import { internal } from "./_generated/api";
import { z } from "zod";

// --- Configuração e Inicialização ---

const getResend = () => {
  const apiKey = process.env.RESEND_API_KEY;
  if (!apiKey) {
    console.error("[EmailService] ERRO: RESEND_API_KEY não encontrada no ambiente do Convex.");
    throw new Error("RESEND_API_KEY não está configurada no painel do Convex.");
  }
  return new Resend(apiKey);
};

// --- Validação com Zod ---

const emailSchema = z.object({
  to: z.string().email("Endereço de email inválido"),
  subject: z.string().min(1, "Assunto é obrigatório"),
  html: z.string().min(1, "Corpo do email (HTML) é obrigatório"),
  text: z.string().optional(), // Versão texto puro
  from: z.string().optional(),
  tags: z.array(z.object({ name: z.string(), value: z.string() })).optional(),
});

type EmailPayload = z.infer<typeof emailSchema>;

// --- Lógica de Retries e Sanitização ---

const sanitizeTagValue = (value: string) => {
  // Resend tags: ASCII letters, numbers, underscores, or dashes
  return value
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "") // Remove acentos
    .replace(/[^a-zA-Z0-9_-]/g, "_") // Substitui qualquer não-ASCII por underscore
    .substring(0, 256); // Limite de tamanho se houver
};

const MAX_RETRIES = 3;
const INITIAL_BACKOFF = 1000; // 1 segundo

async function withRetry<T>(
  fn: () => Promise<T>,
  retries: number = MAX_RETRIES,
  delay: number = INITIAL_BACKOFF,
): Promise<T> {
  try {
    return await fn();
  } catch (error: any) {
    // Se for erro de restrição de sandbox do Resend, não adianta retentar
    const isSandboxError =
      error.message?.includes("You can only send testing emails to your own email address") ||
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

// --- Ação Interna para Envio de Email ---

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
    // 1. Validação
    const validation = emailSchema.safeParse(args);
    if (!validation.success) {
      const errorMsg = validation.error.errors.map((e) => e.message).join(", ");
      console.error(`[EmailService] Erro de validação: ${errorMsg}`);
      throw new Error(`Validação falhou: ${errorMsg}`);
    }

    // Agora que o domínio está verificado, usamos o endereço oficial.
    const defaultFrom = "FightFlow <noreply@fightflowtm.com.br>";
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
        friendlyError =
          "Resend em modo Sandbox: O domínio não foi verificado. Você só pode enviar emails para fightflowoficial@gmail.com. Verifique seu domínio em resend.com/domains.";
        console.error(`[EmailService] ATENÇÃO: ${friendlyError}`);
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

// --- Ação para Envio de Boas-vindas ao Aluno ---

export const sendWelcomeEmail = internalAction({
  args: {
    studentId: v.id("members"),
  },
  handler: async (ctx, args): Promise<{ success: boolean; error?: string }> => {
    // 1. Buscar dados do aluno, CT e categoria
    // Nota: Como estamos em uma internalAction, usamos runQuery para buscar os dados
    const student = await ctx.runQuery(internal.emails.getStudentDataForEmail, {
      studentId: args.studentId,
    });

    if (!student || !student.email) {
      console.error(`[EmailService] Aluno ${args.studentId} não encontrado ou sem email.`);
      return { success: false, error: "Aluno não encontrado ou sem email." };
    }

    console.log(
      `[EmailService] Preparando email de boas-vindas para aluno: ${student.name} (${student.email})`,
    );

    // 2. Gerar o template
    const { html, text } = getStudentWelcomeTemplate({
      studentName: student.name,
      ctName: student.ctName,
      categoryName: student.categoryName,
      schedule: student.schedule,
      time: student.time,
      teacher: student.teacher,
      description: student.description,
      address: student.address,
      supportEmail: student.supportEmail,
      supportPhone: student.supportPhone,
      primaryColor: student.primaryColor,
    });

    // 3. Enviar o email usando a ação existente
    // Adicionamos tags para tracking conforme solicitado
    return await ctx.runAction(internal.emails.sendEmail, {
      to: student.email,
      subject: `Bem-vindo ao ${student.ctName}! 🥊`,
      html,
      text,
      identifier: `welcome_student_${args.studentId}`,
      tags: [
        { name: "category", value: "welcome_email" },
        { name: "student_id", value: sanitizeTagValue(args.studentId) },
        { name: "ct_id", value: sanitizeTagValue(student.ctId) },
      ],
    });
  },
});

// --- Ação para Envio de E-mail de Verificação ---

export const sendVerificationEmail = internalAction({
  args: {
    name: v.string(),
    email: v.string(),
    token: v.string(),
    ctName: v.string(),
    subdomain: v.string(),
  },
  handler: async (ctx, args): Promise<{ success: boolean; error?: string }> => {
    console.log(
      `[EmailService] Preparando e-mail de verificação para: ${args.name} (${args.email})`,
    );

    const verificationUrl = `https://${args.subdomain}.fightflowtm.com.br/login?token=${args.token}`;

    const { html, text } = getVerificationTemplate({
      name: args.name,
      ctName: args.ctName,
      verificationUrl,
    });

    return await ctx.runAction(internal.emails.sendEmail, {
      to: args.email,
      subject: `Ative sua conta no ${args.ctName} 🥊`,
      html,
      text,
      identifier: `verification_${args.email}`,
      tags: [
        { name: "category", value: "verification_email" },
        { name: "ct_name", value: sanitizeTagValue(args.ctName) },
      ],
    });
  },
});

// --- Queries Auxiliares para Email ---

export const getStudentDataForEmail = internalQuery({
  args: { studentId: v.id("members") },
  returns: v.union(
    v.object({
      name: v.string(),
      email: v.optional(v.string()),
      ctId: v.id("cts"),
      ctName: v.string(),
      categoryName: v.string(),
      description: v.optional(v.string()),
      schedule: v.string(),
      time: v.string(),
      teacher: v.optional(v.string()),
      address: v.optional(v.string()),
      supportEmail: v.optional(v.string()),
      supportPhone: v.optional(v.string()),
      primaryColor: v.optional(v.string()),
    }),
    v.null(),
  ),
  handler: async (ctx, args) => {
    const student = await ctx.db.get(args.studentId);
    if (!student) return null;

    const ct = await ctx.db.get(student.ctId);
    if (!ct) return null;

    const category = student.categoryId ? await ctx.db.get(student.categoryId) : null;

    return {
      name: student.name,
      email: student.email,
      ctId: student.ctId,
      ctName: ct.name,
      categoryName: category?.name || "Geral",
      description: category?.description,
      schedule: category?.schedule || "A combinar",
      time: category?.time || "A combinar",
      teacher: category?.teacher,
      address: ct.address,
      supportEmail: ct.email,
      supportPhone: ct.phone,
      primaryColor: ct.primaryColor,
    };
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

// --- Exemplo de Template HTML (Função Auxiliar) ---

export const getWelcomeTemplate = (name: string) => {
  const html = `
    <!DOCTYPE html>
    <html lang="pt-BR">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Bem-vindo ao FightFlow</title>
      <style>
        body { font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; line-height: 1.6; color: #1a1a1a; margin: 0; padding: 0; background-color: #f4f4f4; }
        .container { max-width: 600px; margin: 20px auto; background: #ffffff; border-radius: 12px; overflow: hidden; box-shadow: 0 4px 15px rgba(0,0,0,0.05); }
        .header { background: #000000; padding: 40px 20px; text-align: center; }
        .header h1 { color: #ffffff; margin: 0; font-size: 28px; letter-spacing: 1px; }
        .header span { color: #ff6b00; }
        .content { padding: 40px 30px; }
        .greeting { font-size: 22px; font-weight: bold; margin-bottom: 20px; color: #333; }
        .step-card { background: #f9f9f9; border-left: 4px solid #ff6b00; padding: 15px 20px; margin-bottom: 15px; border-radius: 0 8px 8px 0; }
        .step-title { font-weight: bold; color: #ff6b00; display: block; margin-bottom: 5px; }
        .cta-button { display: inline-block; background-color: #ff6b00; color: #ffffff !important; padding: 16px 32px; text-decoration: none; border-radius: 8px; font-weight: bold; margin: 30px 0; text-align: center; }
        .footer { padding: 30px; background: #f9f9f9; text-align: center; font-size: 13px; color: #888; border-top: 1px solid #eee; }
        .footer-links { margin-bottom: 15px; }
        .footer-links a { color: #ff6b00; text-decoration: none; margin: 0 10px; }
      </style>
    </head>
    <body>
      <div class="container">
        <div class="header">
          <h1>Fight<span>Flow</span></h1>
        </div>
        <div class="content">
          <div class="greeting">Olá, ${name}! 🥊</div>
          <p>Seja muito bem-vindo ao <strong>FightFlow</strong>! Sua conta foi ativada com sucesso e agora você faz parte da elite da gestão de artes marciais.</p>
          
          <p>Preparamos alguns passos rápidos para você começar com o pé direito:</p>
          
          <div class="step-card">
            <span class="step-title">1. Complete seu Perfil</span>
            Acesse as configurações para personalizar sua experiência e do seu CT.
          </div>
          
          <div class="step-card">
            <span class="step-title">2. Cadastre suas Modalidades</span>
            Defina quais artes marciais e turmas você oferece.
          </div>
          
          <div class="step-card">
            <span class="step-title">3. Explore o Dashboard</span>
            Acompanhe métricas em tempo real sobre seus alunos e pagamentos.
          </div>

          <div style="text-align: center;">
            <a href="https://www.fightflowtm.com.br/dashboard" class="cta-button">ACESSAR MEU PAINEL</a>
          </div>

          <p>Se precisar de qualquer ajuda, nossa equipe de suporte está de prontidão através do email <a href="mailto:suporte@fightflowtm.com.br" style="color: #ff6b00;">suporte@fightflowtm.com.br</a>.</p>
          
          <p>Nos vemos no tatame!</p>
        </div>
        <div class="footer">
          <div class="footer-links">
            <a href="https://www.fightflowtm.com.br/termos">Termos de Uso</a> | 
            <a href="https://www.fightflowtm.com.br/privacidade">Privacidade</a>
          </div>
          <p>© ${new Date().getFullYear()} FightFlow. Todos os direitos reservados.<br>
          Esta é uma mensagem automática de boas-vindas após a ativação de conta.<br>
          <a href="{{unsubscribe_url}}" style="color: #888;">Descadastrar-se</a></p>
        </div>
      </div>
    </body>
    </html>
  `;

  const text = `
Olá, ${name}! 🥊

Seja muito bem-vindo ao FightFlow! Sua conta foi ativada com sucesso.

PRÓXIMOS PASSOS:
1. Complete seu Perfil: Acesse as configurações para personalizar sua experiência.
2. Cadastre suas Modalidades: Defina as artes marciais e turmas.
3. Explore o Dashboard: Acompanhe métricas em tempo real.

ACESSAR PAINEL: https://www.fightflowtm.com.br/dashboard

SUPORTE: suporte@fightflowtm.com.br

© ${new Date().getFullYear()} FightFlow. Todos os direitos reservados.
  `;

  return { html, text };
};

export const getVerificationTemplate = (data: {
  name: string;
  ctName: string;
  verificationUrl: string;
}) => {
  const html = `
    <!DOCTYPE html>
    <html lang="pt-BR">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Ative sua conta - ${data.ctName}</title>
      <style>
        body { font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; line-height: 1.6; color: #1a1a1a; margin: 0; padding: 0; background-color: #f4f4f4; }
        .container { max-width: 600px; margin: 20px auto; background: #ffffff; border-radius: 12px; overflow: hidden; box-shadow: 0 4px 15px rgba(0,0,0,0.05); }
        .header { background: #000000; padding: 40px 20px; text-align: center; }
        .header h1 { color: #ffffff; margin: 0; font-size: 24px; }
        .header span { color: #ff6b00; }
        .content { padding: 40px 30px; text-align: center; }
        .greeting { font-size: 22px; font-weight: bold; margin-bottom: 20px; color: #333; }
        .cta-button { display: inline-block; background-color: #ff6b00; color: #ffffff !important; padding: 16px 32px; text-decoration: none; border-radius: 8px; font-weight: bold; margin: 30px 0; }
        .footer { padding: 30px; background: #f9f9f9; text-align: center; font-size: 13px; color: #888; border-top: 1px solid #eee; }
      </style>
    </head>
    <body>
      <div class="container">
        <div class="header">
          <h1>Fight<span>Flow</span></h1>
        </div>
        <div class="content">
          <div class="greeting">Olá, ${data.name}! 🥋</div>
          <p>Seja bem-vindo ao <strong>${data.ctName}</strong>! Sua conta foi criada com sucesso.</p>
          <p>Para começar a acompanhar seus treinos e mensalidades, precisamos apenas que você confirme seu e-mail clicando no botão abaixo:</p>
          
          <a href="${data.verificationUrl}" class="cta-button">ATIVAR MINHA CONTA</a>
          
          <p style="font-size: 12px; color: #888; margin-top: 20px;">
            Se o botão acima não funcionar, copie e cole o link abaixo no seu navegador:<br>
            <a href="${data.verificationUrl}" style="color: #ff6b00;">${data.verificationUrl}</a>
          </p>
        </div>
        <div class="footer">
          <p>© ${new Date().getFullYear()} ${data.ctName} via FightFlow. Todos os direitos reservados.</p>
        </div>
      </div>
    </body>
    </html>
  `;

  const text = `
Olá, ${data.name}! 🥋

Bem-vindo ao ${data.ctName}! Sua conta foi criada com sucesso.

Para ativar sua conta, acesse o link abaixo:
${data.verificationUrl}

© ${new Date().getFullYear()} ${data.ctName} via FightFlow.
  `;

  return { html, text };
};

export const getStudentWelcomeTemplate = (data: {
  studentName: string;
  ctName: string;
  categoryName: string;
  schedule: string;
  time: string;
  teacher?: string;
  description?: string; // Ementa/Descrição
  address?: string;
  supportEmail?: string;
  supportPhone?: string;
  primaryColor?: string;
}) => {
  const brandColor = data.primaryColor || "#ff6b00";
  const studentPortalUrl = "https://www.fightflowtm.com.br/login"; // Ajustar se necessário

  const html = `
    <!DOCTYPE html>
    <html lang="pt-BR">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Bem-vindo ao ${data.ctName}</title>
      <style>
        body { font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; line-height: 1.6; color: #1a1a1a; margin: 0; padding: 0; background-color: #f4f4f4; }
        .container { max-width: 600px; margin: 20px auto; background: #ffffff; border-radius: 12px; overflow: hidden; box-shadow: 0 4px 15px rgba(0,0,0,0.05); }
        .header { background: #000000; padding: 40px 20px; text-align: center; }
        .header h1 { color: #ffffff; margin: 0; font-size: 24px; }
        .header span { color: ${brandColor}; }
        .content { padding: 40px 30px; }
        .greeting { font-size: 22px; font-weight: bold; margin-bottom: 20px; color: #333; }
        .info-section { background: #f9f9f9; border-radius: 8px; padding: 20px; margin: 20px 0; border-left: 4px solid ${brandColor}; }
        .info-title { font-weight: bold; color: ${brandColor}; margin-bottom: 10px; display: block; text-transform: uppercase; font-size: 14px; }
        .info-item { margin-bottom: 8px; font-size: 15px; }
        .info-label { font-weight: bold; color: #555; }
        .cta-button { display: inline-block; background-color: ${brandColor}; color: #ffffff !important; padding: 16px 32px; text-decoration: none; border-radius: 8px; font-weight: bold; margin: 30px 0; text-align: center; }
        .footer { padding: 30px; background: #f9f9f9; text-align: center; font-size: 13px; color: #888; border-top: 1px solid #eee; }
        .support-info { margin-top: 20px; font-size: 14px; color: #666; }
      </style>
    </head>
    <body>
      <div class="container">
        <div class="header">
          <h1>Bem-vindo ao <span>${data.ctName}</span></h1>
        </div>
        <div class="content">
          <div class="greeting">Olá, ${data.studentName}! 🥋</div>
          <p>É um prazer ter você conosco! Sua matrícula foi confirmada com sucesso e agora você faz parte do time <strong>${data.ctName}</strong>.</p>
          
          <div class="info-section">
            <span class="info-title">Detalhes da sua Matrícula</span>
            <div class="info-item"><span class="info-label">Modalidade:</span> ${data.categoryName}</div>
            <div class="info-item"><span class="info-label">Dias:</span> ${data.schedule}</div>
            <div class="info-item"><span class="info-label">Horário:</span> ${data.time}</div>
            ${data.teacher ? `<div class="info-item"><span class="info-label">Professor:</span> ${data.teacher}</div>` : ""}
            ${data.address ? `<div class="info-item"><span class="info-label">Local:</span> ${data.address}</div>` : ""}
          </div>

          ${
            data.description
              ? `
          <div class="info-section">
            <span class="info-title">Ementa / Sobre a Modalidade</span>
            <p style="margin: 0; font-size: 14px; color: #666;">${data.description}</p>
          </div>
          `
              : ""
          }

          <h3>Próximos Passos:</h3>
          <ul>
            <li>Compareça ao CT no horário agendado com roupas confortáveis para o treino.</li>
            <li>Apresente-se ao seu professor</li>
            <li>Acesse nosso portal do aluno para acompanhar seu progresso e pagamentos.</li>
          </ul>

          <div style="text-align: center;">
            <a href="${studentPortalUrl}" class="cta-button">ACESSAR PORTAL DO ALUNO</a>
          </div>

          <div class="support-info">
            <p><strong>Canais de Suporte:</strong></p>
            ${data.supportEmail ? `<p>Email: <a href="mailto:${data.supportEmail}" style="color: ${brandColor};">${data.supportEmail}</a></p>` : ""}
            ${data.supportPhone ? `<p>WhatsApp/Telefone: ${data.supportPhone}</p>` : ""}
          </div>
          
          <p>Nos vemos no tatame!</p>
        </div>
        <div class="footer">
          <p>© ${new Date().getFullYear()} ${data.ctName} via FightFlow. Todos os direitos reservados.</p>
        </div>
      </div>
    </body>
    </html>
  `;

  const text = `
Olá, ${data.studentName}! 🥋

Bem-vindo ao ${data.ctName}! Sua matrícula foi confirmada.

DETALHES DA MATRÍCULA:
- Modalidade: ${data.categoryName}
- Dias: ${data.schedule}
- Horário: ${data.time}
${data.teacher ? `- Professor: ${data.teacher}` : ""}
${data.address ? `- Local: ${data.address}` : ""}

PRÓXIMOS PASSOS:
1. Compareça ao CT no horário agendado.
2. Apresente-se ao seu professor.
3. Acesse seu portal: ${studentPortalUrl}

SUPORTE:
${data.supportEmail ? `Email: ${data.supportEmail}` : ""}
${data.supportPhone ? `Telefone: ${data.supportPhone}` : ""}

Nos vemos no tatame!
  `;

  return { html, text };
};

export const getInvitationTemplate = (inviteLink: string) => `
  <div style="font-family: sans-serif; max-width: 600px; margin: 0 auto; border: 1px solid #eee; padding: 20px; border-radius: 10px;">
    <div style="text-align: center; margin-bottom: 20px;">
      <h1 style="color: #1a1a1a; margin-bottom: 10px;">Você foi convidado!</h1>
      <p style="color: #666; font-size: 16px;">Você recebeu um convite para acessar o sistema <strong>FightFlow</strong>.</p>
    </div>
    
    <div style="background-color: #f9f9f9; padding: 20px; border-radius: 8px; margin-bottom: 20px; text-align: center;">
      <p style="color: #333; margin-bottom: 20px;">Clique no botão abaixo para ativar sua conta e definir sua senha.</p>
      <a href="${inviteLink}" 
         style="background-color: #000; color: #fff; padding: 12px 24px; text-decoration: none; border-radius: 6px; font-weight: bold; display: inline-block;">
         Ativar minha conta
      </a>
    </div>

    <p style="color: #888; font-size: 14px; text-align: center;">
      Este link é válido por <strong>24 horas</strong>.
    </p>
    
    <hr style="border: 0; border-top: 1px solid #eee; margin: 20px 0;" />
    
    <p style="color: #aaa; font-size: 12px; text-align: center;">
      Se o botão acima não funcionar, copie e cole o link abaixo no seu navegador:<br />
      <span style="word-break: break-all; color: #007bff;">${inviteLink}</span>
    </p>
  </div>
`;
