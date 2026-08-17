export const config = {
  runtime: "edge",
};

function escapeHtml(value: string): string {
  return value
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

function buildSocialPreviewHtml(data: {
  title: string;
  description: string;
  url: string;
  image: string;
  siteName: string;
  ogType?: string;
}): string {
  const title = escapeHtml(data.title);
  const description = escapeHtml(data.description);
  const url = escapeHtml(data.url);
  const image = escapeHtml(data.image);
  const siteName = escapeHtml(data.siteName);
  const ogType = escapeHtml(data.ogType ?? "website");

  return `<!DOCTYPE html>
<html lang="pt-BR">
  <head>
    <meta charset="UTF-8" />
    <title>${title}</title>
    <meta name="description" content="${description}" />
    <meta property="og:title" content="${title}" />
    <meta property="og:description" content="${description}" />
    <meta property="og:url" content="${url}" />
    <meta property="og:type" content="${ogType}" />
    <meta property="og:site_name" content="${siteName}" />
    <meta property="og:image" content="${image}" />
    <meta property="og:image:secure_url" content="${image}" />
    <meta name="twitter:card" content="summary_large_image" />
    <meta name="twitter:title" content="${title}" />
    <meta name="twitter:description" content="${description}" />
    <meta name="twitter:image" content="${image}" />
    <link rel="canonical" href="${url}" />
  </head>
  <body>
    <h1>${title}</h1>
    <p>${description}</p>
  </body>
</html>`;
}

function resolveCtDomainFromHost(
  host: string,
): { domain: string; isCustom: boolean } | null {
  const hostname = host.split(":")[0].toLowerCase().trim();
  const parts = hostname.split(".");

  const isLocalhost =
    hostname === "localhost" || hostname.endsWith(".localhost");
  const isVercel = hostname.endsWith(".vercel.app");
  const isMainDomain = hostname.endsWith("fightflowtm.com.br");

  if (isLocalhost || isVercel) return null;

  if (isMainDomain) {
    if (parts.length < 4) return null;
    const subdomain = parts[0];
    if (
      !subdomain ||
      subdomain === "www" ||
      subdomain === "admin" ||
      subdomain === "app"
    ) {
      return null;
    }
    return { domain: subdomain, isCustom: false };
  }

  return { domain: hostname, isCustom: true };
}

function hostLookupVariants(host: string): string[] {
  const hostname = host.split(":")[0].toLowerCase().trim();
  const variants = [hostname];
  if (hostname.startsWith("www.")) {
    variants.push(hostname.slice(4));
  } else if (hostname.split(".").length >= 2) {
    variants.push(`www.${hostname}`);
  }
  return [...new Set(variants)];
}

function parseProductIdFromPageUrl(pageUrl: string): string | null {
  try {
    const pathname = new URL(pageUrl).pathname;
    const match = pathname.match(/\/loja\/produto\/([^/?#]+)/);
    return match?.[1] ?? null;
  } catch {
    return null;
  }
}

function getConvexSiteBaseUrl(): string | null {
  const site =
    process.env.CONVEX_SITE_URL ||
    process.env.VITE_CONVEX_SITE_URL;
  if (site) return site.replace(/\/$/, "");

  const cloud =
    process.env.VITE_CONVEX_URL ||
    process.env.CONVEX_URL ||
    process.env.NEXT_PUBLIC_CONVEX_URL;
  if (!cloud) return null;
  return cloud.replace(/\.convex\.cloud\/?$/i, ".convex.site");
}

type SocialPreviewData = {
  title: string;
  description: string;
  image: string | null;
  siteName: string;
  previewType: "ct" | "product";
};

async function fetchSocialPreviewByHost(
  convexSite: string,
  hostname: string,
  productId?: string | null,
): Promise<SocialPreviewData | null> {
  const params = new URLSearchParams({ hostname });
  if (productId) {
    params.set("productId", productId);
  }
  const res = await fetch(`${convexSite}/api/social-preview?${params}`, {
    headers: { Accept: "application/json" },
  });
  if (!res.ok) return null;
  const data = (await res.json()) as {
    found?: boolean;
    previewType?: "ct" | "product";
    title?: string;
    description?: string;
    image?: string | null;
    siteName?: string;
    error?: string;
  };
  if (!data.found || !data.title) return null;
  return {
    title: data.title,
    description: data.description ?? "",
    image: data.image ?? null,
    siteName: data.siteName ?? data.title,
    previewType: data.previewType === "product" ? "product" : "ct",
  };
}

export default async function handler(request: Request): Promise<Response> {
  const url = new URL(request.url);
  const pageUrl = url.searchParams.get("pageUrl") || url.toString();
  const host =
    url.searchParams.get("host") ||
    request.headers.get("host") ||
    new URL(pageUrl).host;

  const ctQuery = resolveCtDomainFromHost(host);
  if (!ctQuery) {
    return new Response("Not a CT host", { status: 404 });
  }

  const convexSite = getConvexSiteBaseUrl();
  if (!convexSite) {
    return new Response("Convex URL not configured", { status: 503 });
  }

  const productId = parseProductIdFromPageUrl(pageUrl);
  const hostVariants = ctQuery.isCustom ? hostLookupVariants(host) : [host];
  let preview: SocialPreviewData | null = null;

  for (const lookupHost of hostVariants) {
    preview = await fetchSocialPreviewByHost(convexSite, lookupHost, productId);
    if (preview) break;
  }

  if (!preview) {
    return new Response(
      `CT not found in Convex (${convexSite}) for host: ${host}. Confira se VITE_CONVEX_URL na Vercel aponta para o mesmo deployment onde o domínio está ativo (prod: vibrant-gull-684 / dev: brave-tiger-480).`,
      {
        status: 404,
        headers: {
          "X-Social-Preview": "miss",
          "X-Convex-Site": convexSite,
        },
      },
    );
  }

  const origin = new URL(pageUrl).origin;
  const image =
    preview.image && preview.image.startsWith("http")
      ? preview.image
      : `${origin}/apple-touch-icon.png`;

  const html = buildSocialPreviewHtml({
    title: preview.title,
    description: preview.description,
    url: pageUrl,
    image,
    siteName: preview.siteName,
    ogType: preview.previewType === "product" ? "product" : "website",
  });

  const bytes = new TextEncoder().encode(html);

  return new Response(html, {
    status: 200,
    headers: {
      "Content-Type": "text/html; charset=utf-8",
      "Content-Length": String(bytes.length),
      "Cache-Control": "public, max-age=300, s-maxage=3600",
      "Accept-Ranges": "none",
      "X-Social-Preview": preview.previewType,
    },
  });
}
