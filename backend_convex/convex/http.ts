import { httpRouter } from "convex/server";
import { httpAction } from "./_generated/server";
import { api, internal } from "./_generated/api";
import type { Id } from "./_generated/dataModel";

const http = httpRouter();

function getHubProvisionSecret(): string {
  const secret = process.env.HUB_PROVISION_SECRET;
  if (!secret) {
    throw new Error("HUB_PROVISION_SECRET não configurado.");
  }
  return secret;
}

function jsonResponse(body: unknown, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json",
      "Access-Control-Allow-Origin": "*",
    },
  });
}

/** Preview Open Graph para crawlers (WhatsApp, Facebook, etc.). Público, sem auth. */
http.route({
  path: "/api/social-preview",
  method: "GET",
  handler: httpAction(async (ctx, request) => {
    const url = new URL(request.url);
    let hostname = (url.searchParams.get("hostname") ?? "").toLowerCase().trim();
    const productIdParam = url.searchParams.get("productId")?.trim();

    if (!hostname) {
      const domain = (url.searchParams.get("domain") ?? "").toLowerCase().trim();
      const isCustom = url.searchParams.get("isCustom") === "1";
      if (!domain) {
        return new Response(JSON.stringify({ found: false }), {
          status: 400,
          headers: { "Content-Type": "application/json" },
        });
      }
      hostname = isCustom ? domain : `${domain}.fightflowtm.com.br`;
    }

    if (productIdParam) {
      try {
        const productPreview = await ctx.runQuery(api.store.getProductSocialPreviewByHostname, {
          hostname,
          productId: productIdParam as Id<"storeProducts">,
        });

        if (productPreview) {
          return new Response(
            JSON.stringify({
              found: true,
              previewType: "product",
              title: productPreview.title,
              description: productPreview.description,
              image: productPreview.image,
              siteName: productPreview.siteName,
            }),
            {
              status: 200,
              headers: {
                "Content-Type": "application/json",
                "Access-Control-Allow-Origin": "*",
                "Cache-Control": "public, max-age=300",
              },
            },
          );
        }
      } catch {
        /* productId inválido — fallback para preview do CT */
      }
    }

    const preview = await ctx.runQuery(api.cts.getSocialPreviewByHostname, {
      hostname,
    });

    if (!preview) {
      return new Response(JSON.stringify({ found: false }), {
        status: 404,
        headers: { "Content-Type": "application/json" },
      });
    }

    return new Response(
      JSON.stringify({
        found: true,
        previewType: "ct",
        title: preview.title,
        description: preview.description,
        image: preview.image,
        siteName: preview.title,
        themeColor: preview.themeColor,
      }),
      {
        status: 200,
        headers: {
          "Content-Type": "application/json",
          "Access-Control-Allow-Origin": "*",
          "Cache-Control": "public, max-age=300",
        },
      },
    );
  }),
});

http.route({
  path: "/api/hub/provision",
  method: "OPTIONS",
  handler: httpAction(async () => {
    return new Response(null, {
      status: 204,
      headers: {
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Methods": "POST, OPTIONS",
        "Access-Control-Allow-Headers": "Content-Type, Authorization",
      },
    });
  }),
});

http.route({
  path: "/api/hub/provision",
  method: "POST",
  handler: httpAction(async (ctx, request) => {
    try {
      const authHeader = request.headers.get("Authorization");
      const expected = `Bearer ${getHubProvisionSecret()}`;
      if (!authHeader || authHeader !== expected) {
        return jsonResponse({ error: "Não autorizado." }, 401);
      }

      const body = (await request.json()) as {
        name?: string;
        email?: string;
        whatsapp?: string;
        company?: string;
        hubLeadId?: string;
      };

      if (!body.name?.trim() || !body.email?.trim()) {
        return jsonResponse({ error: "name e email são obrigatórios." }, 400);
      }

      const result = await ctx.runMutation(internal.hubProvisioning.provisionFromHub, {
        name: body.name.trim(),
        email: body.email.trim(),
        whatsapp: body.whatsapp?.trim() || undefined,
        company: body.company?.trim() || undefined,
        hubLeadId: body.hubLeadId?.trim() || undefined,
      });

      return jsonResponse(result, 201);
    } catch (error) {
      const message = error instanceof Error ? error.message : "Erro ao provisionar.";
      const status = message.includes("já está cadastrado") ? 409 : 400;
      return jsonResponse({ error: message }, status);
    }
  }),
});

const hubCorsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, PATCH, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization",
};

function authorizeHubRequest(request: Request): boolean {
  const authHeader = request.headers.get("Authorization");
  const expected = `Bearer ${getHubProvisionSecret()}`;
  return !!authHeader && authHeader === expected;
}

function parseHubIdentityFromSearch(url: URL): {
  fightflowLeadId?: string;
  subdomain?: string;
  email?: string;
} {
  return {
    fightflowLeadId: url.searchParams.get("fightflowLeadId")?.trim() || undefined,
    subdomain: url.searchParams.get("subdomain")?.trim() || undefined,
    email: url.searchParams.get("email")?.trim() || undefined,
  };
}

type HubIdentityBody = {
  fightflowLeadId?: string;
  subdomain?: string;
  email?: string;
};

function registerHubRoute(
  path: string,
  methods: Array<"GET" | "POST" | "PATCH">,
  handler: (
    ctx: Parameters<Parameters<typeof httpAction>[0]>[0],
    request: Request,
  ) => Promise<Response>,
): void {
  http.route({
    path,
    method: "OPTIONS",
    handler: httpAction(async () => {
      return new Response(null, { status: 204, headers: hubCorsHeaders });
    }),
  });

  for (const method of methods) {
    http.route({
      path,
      method,
      handler: httpAction(handler),
    });
  }
}

registerHubRoute("/api/hub/ct", ["GET"], async (ctx, request) => {
  try {
    if (!authorizeHubRequest(request)) {
      return jsonResponse({ error: "Não autorizado." }, 401);
    }

    const identity = parseHubIdentityFromSearch(new URL(request.url));
    const snapshot = await ctx.runQuery(internal.hubAdmin.getCtOpsSnapshot, { identity });
    return jsonResponse(snapshot, 200);
  } catch (error) {
    const message = error instanceof Error ? error.message : "Erro ao buscar CT.";
    return jsonResponse({ error: message }, 400);
  }
});

registerHubRoute("/api/hub/ct/modules", ["PATCH"], async (ctx, request) => {
  try {
    if (!authorizeHubRequest(request)) {
      return jsonResponse({ error: "Não autorizado." }, 401);
    }

    const body = (await request.json()) as HubIdentityBody & {
      module?: string;
      enabled?: boolean;
    };

    if (!body.module || typeof body.enabled !== "boolean") {
      return jsonResponse({ error: "module e enabled são obrigatórios." }, 400);
    }

    const snapshot = await ctx.runMutation(internal.hubAdmin.setCtModule, {
      identity: {
        fightflowLeadId: body.fightflowLeadId,
        subdomain: body.subdomain,
        email: body.email,
      },
      module: body.module as
        | "site"
        | "store"
        | "events"
        | "facial"
        | "sponsors"
        | "brandedLauncher",
      enabled: body.enabled,
    });

    return jsonResponse(snapshot, 200);
  } catch (error) {
    const message = error instanceof Error ? error.message : "Erro ao atualizar módulo.";
    return jsonResponse({ error: message }, 400);
  }
});

registerHubRoute("/api/hub/access/send-email", ["POST"], async (ctx, request) => {
  try {
    if (!authorizeHubRequest(request)) {
      return jsonResponse({ error: "Não autorizado." }, 401);
    }

    const body = (await request.json()) as HubIdentityBody & { whatsapp?: string };
    const result = await ctx.runMutation(internal.hubAdmin.sendAccessEmail, {
      identity: {
        fightflowLeadId: body.fightflowLeadId,
        subdomain: body.subdomain,
        email: body.email,
      },
      whatsapp: body.whatsapp,
    });

    return jsonResponse(result, 200);
  } catch (error) {
    const message = error instanceof Error ? error.message : "Erro ao enviar convite.";
    return jsonResponse({ error: message }, 400);
  }
});

registerHubRoute("/api/hub/access/generate-link", ["POST"], async (ctx, request) => {
  try {
    if (!authorizeHubRequest(request)) {
      return jsonResponse({ error: "Não autorizado." }, 401);
    }

    const body = (await request.json()) as HubIdentityBody & { whatsapp?: string };
    const result = await ctx.runMutation(internal.hubAdmin.generateAccessLink, {
      identity: {
        fightflowLeadId: body.fightflowLeadId,
        subdomain: body.subdomain,
        email: body.email,
      },
      whatsapp: body.whatsapp,
    });

    return jsonResponse(result, 200);
  } catch (error) {
    const message = error instanceof Error ? error.message : "Erro ao gerar link.";
    return jsonResponse({ error: message }, 400);
  }
});

registerHubRoute("/api/hub/ct/link", ["POST"], async (ctx, request) => {
  try {
    if (!authorizeHubRequest(request)) {
      return jsonResponse({ error: "Não autorizado." }, 401);
    }

    const body = (await request.json()) as HubIdentityBody & { subdomain?: string };
    if (!body.subdomain?.trim()) {
      return jsonResponse({ error: "subdomain é obrigatório." }, 400);
    }

    const result = await ctx.runMutation(internal.hubAdmin.linkLeadToCt, {
      identity: {
        fightflowLeadId: body.fightflowLeadId,
        subdomain: body.subdomain,
        email: body.email,
      },
      subdomain: body.subdomain.trim(),
    });

    return jsonResponse(result, 200);
  } catch (error) {
    const message = error instanceof Error ? error.message : "Erro ao vincular CT.";
    return jsonResponse({ error: message }, 400);
  }
});

registerHubRoute("/api/hub/ct/sync", ["POST"], async (ctx, request) => {
  try {
    if (!authorizeHubRequest(request)) {
      return jsonResponse({ error: "Não autorizado." }, 401);
    }

    const body = (await request.json()) as HubIdentityBody;
    const result = await ctx.runMutation(internal.hubAdmin.syncLeadCtLink, {
      identity: {
        fightflowLeadId: body.fightflowLeadId,
        subdomain: body.subdomain,
        email: body.email,
      },
    });

    return jsonResponse(result, 200);
  } catch (error) {
    const message = error instanceof Error ? error.message : "Erro ao sincronizar CT.";
    return jsonResponse({ error: message }, 400);
  }
});

registerHubRoute("/api/hub/ct/roster", ["GET"], async (ctx, request) => {
  try {
    if (!authorizeHubRequest(request)) {
      return jsonResponse({ error: "Não autorizado." }, 401);
    }

    const identity = parseHubIdentityFromSearch(new URL(request.url));
    const roster = await ctx.runQuery(internal.hubAdmin.getCtRoster, { identity });
    return jsonResponse(roster, 200);
  } catch (error) {
    const message = error instanceof Error ? error.message : "Erro ao buscar roster.";
    return jsonResponse({ error: message }, 400);
  }
});

registerHubRoute("/api/hub/ct/logs", ["GET"], async (ctx, request) => {
  try {
    if (!authorizeHubRequest(request)) {
      return jsonResponse({ error: "Não autorizado." }, 401);
    }

    const url = new URL(request.url);
    const limitParam = url.searchParams.get("limit");
    const limit = limitParam ? parseInt(limitParam) : 100;

    const logs = await ctx.runQuery(internal.hubAdmin.getPlatformAuditLogs, { limit });
    return jsonResponse(logs, 200);
  } catch (error) {
    const message = error instanceof Error ? error.message : "Erro ao buscar logs.";
    return jsonResponse({ error: message }, 400);
  }
});

registerHubRoute("/api/hub/ct/error-logs", ["GET"], async (ctx, request) => {
  try {
    if (!authorizeHubRequest(request)) {
      return jsonResponse({ error: "Não autorizado." }, 401);
    }

    const url = new URL(request.url);
    const limitParam = url.searchParams.get("limit");
    const limit = limitParam ? parseInt(limitParam) : 200;

    const logs = await ctx.runQuery(internal.hubAdmin.getPlatformErrorLogs, { limit });
    return jsonResponse(logs, 200);
  } catch (error) {
    const message = error instanceof Error ? error.message : "Erro ao buscar logs de erro.";
    return jsonResponse({ error: message }, 400);
  }
});

http.route({
  path: "/api/webhooks/mercadopago",
  method: "POST",
  handler: httpAction(async (ctx, request) => {
    try {
      const url = new URL(request.url);
      const body = await request.json().catch(() => ({}));

      let mpPaymentId = url.searchParams.get("data.id");
      if (!mpPaymentId && body.data && body.data.id) {
        mpPaymentId = String(body.data.id);
      }
      if (!mpPaymentId && body.resource) {
        const parts = body.resource.split("/");
        mpPaymentId = parts[parts.length - 1];
      }

      if (!mpPaymentId) {
        console.log("[Webhook MP] ID do pagamento não encontrado no corpo ou parâmetros.");
        return new Response("OK", { status: 200 });
      }

      const topic = url.searchParams.get("type") || body.type || body.topic;
      if (topic && topic !== "payment") {
        console.log(`[Webhook MP] Ignorando tópico irrelevante: ${topic}`);
        return new Response("OK", { status: 200 });
      }

      const result = await ctx.runAction(internal.mercadopagoWebhook.verifyAndProcessPaymentAction, {
        mercadopagoPaymentId: mpPaymentId,
      });

      if (!result.success) {
        console.error(`[Webhook MP] Erro ao processar pagamento ${mpPaymentId}: ${result.error}`);
        const status = result.error?.includes("não encontrado") ? 200 : 400;
        return new Response(result.error || "Error", { status });
      }

      console.log(`[Webhook MP] Pagamento ${mpPaymentId} processado com sucesso: ${result.status}`);
      return new Response("OK", { status: 200 });
    } catch (e: any) {
      console.error(`[Webhook MP] Erro no webhook: ${e.message}`);
      return new Response("Internal Server Error", { status: 500 });
    }
  }),
});

/**
 * Webhook dedicado para pagamentos de assinatura da plataforma FightFlow.
 * Recebe notificações do Mercado Pago para pagamentos gerados pela conta
 * da plataforma (não dos CTs) e aplica o upgrade de plano automaticamente.
 */
http.route({
  path: "/api/webhooks/platform-subscription",
  method: "POST",
  handler: httpAction(async (ctx, request) => {
    try {
      const url = new URL(request.url);
      const body = await request.json().catch(() => ({}));

      let mpPaymentId: string | null = url.searchParams.get("data.id");
      if (!mpPaymentId && body.data?.id) {
        mpPaymentId = String(body.data.id);
      }
      if (!mpPaymentId && body.resource) {
        const parts = (body.resource as string).split("/");
        mpPaymentId = parts[parts.length - 1];
      }

      if (!mpPaymentId) {
        console.log("[PlatformSub Webhook] ID do pagamento não encontrado.");
        return new Response("OK", { status: 200 });
      }

      const topic = url.searchParams.get("type") || body.type || body.topic;
      if (topic && topic !== "payment") {
        return new Response("OK", { status: 200 });
      }

      // Verifica se é um pagamento de assinatura de plataforma
      const subPayment = await ctx.runQuery(
        internal.platformSubscription.getPaymentForWebhook,
        { mercadopagoPaymentId: mpPaymentId },
      );

      if (!subPayment) {
        console.log(`[PlatformSub Webhook] Pagamento ${mpPaymentId} não é de assinatura da plataforma. Ignorando.`);
        return new Response("OK", { status: 200 });
      }

      // Consulta o status atual no MP para confirmar
      const platformAccessToken = process.env["PLATFORM_MERCADOPAGO_ACCESS_TOKEN"];
      if (!platformAccessToken) {
        console.error("[PlatformSub Webhook] PLATFORM_MERCADOPAGO_ACCESS_TOKEN não configurado.");
        return new Response("OK", { status: 200 });
      }

      const mpResponse = await fetch(
        `https://api.mercadopago.com/v1/payments/${mpPaymentId}`,
        { headers: { Authorization: `Bearer ${platformAccessToken}` } },
      );

      if (!mpResponse.ok) {
        console.error(`[PlatformSub Webhook] Erro ao consultar MP: ${mpResponse.status}`);
        return new Response("OK", { status: 200 });
      }

      const mpData = await mpResponse.json() as any;
      const mpStatus: string = mpData.status;

      console.log(`[PlatformSub Webhook] Pagamento ${mpPaymentId}: status=${mpStatus}`);

      if (mpStatus === "approved") {
        await ctx.runMutation(internal.platformSubscription.applyPlanUpgrade, {
          subscriptionPaymentId: subPayment._id,
          mercadopagoPaymentId: mpPaymentId,
          mercadopagoStatus: mpStatus,
        });
        console.log(`[PlatformSub Webhook] Plano ${subPayment.planName} aplicado para CT ${subPayment.ctId}.`);
      }

      return new Response("OK", { status: 200 });
    } catch (e: any) {
      console.error(`[PlatformSub Webhook] Erro: ${e.message}`);
      return new Response("Internal Server Error", { status: 500 });
    }
  }),
});

http.route({
  path: "/api/webhooks/platform-subscription",
  method: "OPTIONS",
  handler: httpAction(async () => {
    return new Response(null, {
      status: 204,
      headers: {
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Methods": "POST, OPTIONS",
        "Access-Control-Allow-Headers": "Content-Type",
      },
    });
  }),
});


http.route({
  path: "/api/oauth/mercadopago",
  method: "GET",
  handler: httpAction(async (ctx, request) => {
    try {
      const url = new URL(request.url);
      const code = url.searchParams.get("code");
      const state = url.searchParams.get("state");
      const error = url.searchParams.get("error");

      const htmlHeader = `
        <head>
          <meta charset="utf-8">
          <meta name="viewport" content="width=device-width, initial-scale=1">
          <title>Mercado Pago OAuth - FightFlow</title>
          <style>
            body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif; background-color: #0d0d0d; color: #ffffff; text-align: center; padding: 50px 20px; margin: 0; display: flex; align-items: center; justify-content: center; min-height: 80vh; }
            .card { background: rgba(255, 255, 255, 0.03); border: 1px solid rgba(255, 255, 255, 0.08); border-radius: 24px; padding: 40px 30px; max-width: 420px; width: 100%; box-shadow: 0 8px 32px 0 rgba(0, 0, 0, 0.3); backdrop-filter: blur(16px); }
            .icon { font-size: 64px; margin-bottom: 24px; }
            .icon.success { color: #00e676; text-shadow: 0 0 20px rgba(0, 230, 118, 0.3); }
            .icon.error { color: #ff1744; text-shadow: 0 0 20px rgba(255, 23, 68, 0.3); }
            h1 { font-size: 24px; font-weight: 700; margin: 0 0 12px 0; letter-spacing: -0.5px; }
            p { font-size: 15px; color: #b3b3b3; line-height: 1.6; margin: 0 0 24px 0; }
          </style>
        </head>
      `;

      if (error) {
        return new Response(
          `<html>
            ${htmlHeader}
            <body>
              <div class="card">
                <div class="icon error">✕</div>
                <h1>Falha na Conexão</h1>
                <p>Ocorreu um erro ao autorizar com o Mercado Pago: ${error}</p>
                <p>Por favor, tente novamente a partir do aplicativo.</p>
              </div>
            </body>
          </html>`,
          { headers: { "Content-Type": "text/html; charset=utf-8" }, status: 400 }
        );
      }

      if (!code || !state) {
        return new Response(
          `<html>
            ${htmlHeader}
            <body>
              <div class="card">
                <div class="icon error">✕</div>
                <h1>Dados Inválidos</h1>
                <p>Código de autorização ou identificador do CT ausente.</p>
                <p>Por favor, tente novamente a partir do aplicativo.</p>
              </div>
            </body>
          </html>`,
          { headers: { "Content-Type": "text/html; charset=utf-8" }, status: 400 }
        );
      }

      const redirectUri = `${url.origin}${url.pathname}`;

      const oauthResult = await ctx.runAction(api.mercadopago.handleOAuthCallbackAction, {
        code,
        state,
        redirectUri,
      });

      if (!oauthResult.success) {
        return new Response(
          `<html>
            ${htmlHeader}
            <body>
              <div class="card">
                <div class="icon error">✕</div>
                <h1>Falha ao Conectar</h1>
                <p>${oauthResult.error || "Ocorreu um erro ao salvar as credenciais."}</p>
                <p>Tente novamente a partir do aplicativo.</p>
              </div>
            </body>
          </html>`,
          { headers: { "Content-Type": "text/html; charset=utf-8" }, status: 500 }
        );
      }

      return new Response(
        `<html>
          ${htmlHeader}
          <body>
            <div class="card">
              <div class="icon success">✓</div>
              <h1>Conectado com Sucesso!</h1>
              <p>Sua conta do Mercado Pago foi integrada com sucesso ao FightFlow.</p>
              <p>Você já pode fechar esta janela e retornar ao aplicativo para ver o status atualizado.</p>
            </div>
          </body>
        </html>`,
        { headers: { "Content-Type": "text/html; charset=utf-8" }, status: 200 }
      );
    } catch (e: any) {
      console.error("[OAuth Route Error]", e.message);
      return new Response("Erro interno no processamento do OAuth.", { status: 500 });
    }
  }),
});

// Endpoint público para servir arquivos de _storage com Cache-Control de longa duração (30 dias)
// Evita downloads duplicados de mídias e logos que consomem largura de banda (Data Egress) no plano gratuito.
http.route({
  path: "/api/file",
  method: "OPTIONS",
  handler: httpAction(async () => {
    return new Response(null, {
      status: 204,
      headers: {
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Methods": "GET, OPTIONS",
        "Access-Control-Allow-Headers": "Content-Type, Authorization",
      },
    });
  }),
});

http.route({
  path: "/api/file",
  method: "GET",
  handler: httpAction(async (ctx, request) => {
    const url = new URL(request.url);
    const storageId = url.searchParams.get("storageId");
    if (!storageId) {
      return new Response("Missing storageId", {
        status: 400,
        headers: { "Access-Control-Allow-Origin": "*" },
      });
    }

    try {
      const file = await ctx.storage.get(storageId);
      if (!file) {
        return new Response("File not found", {
          status: 404,
          headers: { "Access-Control-Allow-Origin": "*" },
        });
      }

      const metadata = await ctx.storage.getMetadata(storageId);
      const headers = new Headers();
      headers.set("Content-Type", metadata?.contentType ?? "image/png");
      headers.set("Cache-Control", "public, max-age=2592000, immutable");
      headers.set("Access-Control-Allow-Origin", "*");

      return new Response(file, {
        status: 200,
        headers,
      });
    } catch (e: any) {
      return new Response(`Error: ${e.message}`, {
        status: 500,
        headers: { "Access-Control-Allow-Origin": "*" },
      });
    }
  }),
});

export default http;
