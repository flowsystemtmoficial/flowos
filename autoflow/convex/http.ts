import { httpRouter } from "convex/server";
import { httpAction } from "./_generated/server";
import { api, internal } from "./_generated/api";
import { parseInfinityPayWebhookPayload } from "./lib/infinityPayWebhook";

const http = httpRouter();

/** Preview Open Graph para crawlers (WhatsApp, Facebook, etc.). Público, sem auth. */
http.route({
  path: "/api/social-preview",
  method: "GET",
  handler: httpAction(async (ctx, request) => {
    const url = new URL(request.url);
    let hostname = (url.searchParams.get("hostname") ?? "").toLowerCase().trim();
    const slug = (url.searchParams.get("slug") ?? url.searchParams.get("domain") ?? "")
      .toLowerCase()
      .trim();

    if (!slug && !hostname) {
      return new Response(JSON.stringify({ found: false }), {
        status: 400,
        headers: { "Content-Type": "application/json" },
      });
    }

    const preview = await ctx.runQuery(api.cts.getSocialPreview, {
      slug: slug || hostname,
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
        title: preview.title,
        description: preview.description,
        image: preview.image,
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

/**
 * Webhook de confirmação de pagamento do Checkout Integrado da InfinitePay.
 *
 * Observação: a API pública do Checkout não documenta assinatura HMAC.
 * Para evitar spoofing, exigimos um token compartilhado em querystring:
 * /api/webhooks/infinitypay?token=...
 */
http.route({
  path: "/api/webhooks/infinitypay",
  method: "POST",
  handler: httpAction(async (ctx, request) => {
    const url = new URL(request.url);
    const token = (url.searchParams.get("token") ?? "").trim();
    const expected = process.env.INFINITYPAY_WEBHOOK_TOKEN ?? "";

    if (!expected || token !== expected) {
      return new Response("Unauthorized", { status: 401 });
    }

    const raw = await request.text();
    let parsed: unknown;
    try {
      parsed = JSON.parse(raw);
    } catch {
      return new Response("Invalid JSON", { status: 400 });
    }

    const payload = parseInfinityPayWebhookPayload(parsed);
    if (!payload) {
      return new Response("Invalid payload", { status: 400 });
    }

    await ctx.runMutation(internal.infinityPayInternal.ingestWebhook, {
      raw,
      payload,
    });

    return new Response("OK", { status: 200 });
  }),
});

export default http;
