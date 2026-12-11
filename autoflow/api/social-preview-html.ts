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
}): string {
  const title = escapeHtml(data.title);
  const description = escapeHtml(data.description);
  const url = escapeHtml(data.url);
  const image = escapeHtml(data.image);

  return `<!DOCTYPE html>
<html lang="pt-BR">
  <head>
    <meta charset="UTF-8" />
    <title>${title}</title>
    <meta name="description" content="${description}" />
    <meta property="og:title" content="${title}" />
    <meta property="og:description" content="${description}" />
    <meta property="og:url" content="${url}" />
    <meta property="og:type" content="website" />
    <meta property="og:site_name" content="${title}" />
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

async function fetchCtPreviewBySlug(
  convexSite: string,
  slug: string,
): Promise<{
  title: string;
  description: string;
  image: string | null;
} | null> {
  const params = new URLSearchParams({ slug });
  const res = await fetch(`${convexSite}/api/social-preview?${params}`, {
    headers: { Accept: "application/json" },
  });
  if (!res.ok) return null;
  const data = (await res.json()) as {
    found?: boolean;
    title?: string;
    description?: string;
    image?: string | null;
    error?: string;
  };
  if (!data.found || !data.title) return null;
  return {
    title: data.title,
    description: data.description ?? "",
    image: data.image ?? null,
  };
}

function resolveSlugFromRequest(url: URL): string | null {
  const fromQuery = url.searchParams.get("slug")?.toLowerCase().trim();
  if (fromQuery) return fromQuery;

  const pageUrl = url.searchParams.get("pageUrl");
  if (pageUrl) {
    try {
      const pagePath = new URL(pageUrl).pathname;
      const match = pagePath.match(/^\/t\/([^/]+)/);
      if (match?.[1]) return match[1].toLowerCase();
    } catch {
      /* ignore */
    }
  }

  return null;
}

export default async function handler(request: Request): Promise<Response> {
  const url = new URL(request.url);
  const pageUrl = url.searchParams.get("pageUrl") || url.toString();
  const slug = resolveSlugFromRequest(url);

  if (!slug) {
    return new Response("Missing tenant slug", { status: 404 });
  }

  const convexSite = getConvexSiteBaseUrl();
  if (!convexSite) {
    return new Response("Convex URL not configured", { status: 503 });
  }

  const preview = await fetchCtPreviewBySlug(convexSite, slug);

  if (!preview) {
    return new Response(`CT not found in Convex for slug: ${slug}`, {
      status: 404,
      headers: {
        "X-Social-Preview": "miss",
        "X-Convex-Site": convexSite,
      },
    });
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
  });

  const bytes = new TextEncoder().encode(html);

  return new Response(html, {
    status: 200,
    headers: {
      "Content-Type": "text/html; charset=utf-8",
      "Content-Length": String(bytes.length),
      "Cache-Control": "public, max-age=300, s-maxage=3600",
      "Accept-Ranges": "none",
      "X-Social-Preview": "ct",
    },
  });
}
