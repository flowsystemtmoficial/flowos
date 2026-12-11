export const config = {
  runtime: "edge",
};

import { getConvexSiteBaseUrl } from "../lib/pwa-manifest.js";

const VALID_SIZES = new Set(["180", "192", "512"]);

const PLATFORM_ICONS: Record<string, string> = {
  "180": "/apple-touch-icon.png",
  "192": "/icon-192.png",
  "512": "/icon-512.png",
};

async function fetchCtImageUrl(
  convexSite: string,
  slug: string,
): Promise<string | null> {
  const res = await fetch(
    `${convexSite}/api/social-preview?${new URLSearchParams({ slug })}`,
    { headers: { Accept: "application/json" } },
  );
  if (!res.ok) return null;

  const data = (await res.json()) as {
    found?: boolean;
    image?: string | null;
  };

  if (!data.found || !data.image) return null;
  return data.image;
}

function platformIconRedirect(origin: string, size: string): Response {
  const path = PLATFORM_ICONS[size] ?? PLATFORM_ICONS["512"];
  return Response.redirect(`${origin.replace(/\/$/, "")}${path}`, 302);
}

export async function buildPwaIconResponse(request: Request): Promise<Response> {
  const url = new URL(request.url);
  const origin = url.origin;
  const slug = url.searchParams.get("slug")?.toLowerCase().trim();
  const sizeParam = url.searchParams.get("size") ?? "512";
  const size = VALID_SIZES.has(sizeParam) ? sizeParam : "512";

  if (!slug) {
    return platformIconRedirect(origin, size);
  }

  const convexSite = getConvexSiteBaseUrl();
  if (!convexSite) {
    return platformIconRedirect(origin, size);
  }

  const imageUrl = await fetchCtImageUrl(convexSite, slug);
  if (!imageUrl) {
    return platformIconRedirect(origin, size);
  }

  const imageRes = await fetch(imageUrl);
  if (!imageRes.ok) {
    return platformIconRedirect(origin, size);
  }

  const contentType = imageRes.headers.get("content-type") ?? "image/png";
  const body = await imageRes.arrayBuffer();

  return new Response(body, {
    status: 200,
    headers: {
      "Content-Type": contentType,
      "Cache-Control": "public, max-age=3600, stale-while-revalidate=86400",
    },
  });
}

export default async function handler(request: Request): Promise<Response> {
  return buildPwaIconResponse(request);
}
