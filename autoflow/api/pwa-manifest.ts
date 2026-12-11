export const config = {
  runtime: "edge",
};

import {
  buildCtManifest,
  buildPlatformManifest,
  getConvexSiteBaseUrl,
  resolveSlugFromRequest,
  type CtPwaPreview,
} from "../lib/pwa-manifest.js";

async function fetchCtPreview(
  convexSite: string,
  slug: string,
): Promise<CtPwaPreview | null> {
  const params = new URLSearchParams({ slug });
  return fetchCtPreviewByParams(convexSite, params);
}

async function fetchCtPreviewByParams(
  convexSite: string,
  params: URLSearchParams,
): Promise<CtPwaPreview | null> {
  const res = await fetch(`${convexSite}/api/social-preview?${params}`, {
    headers: { Accept: "application/json" },
  });
  if (!res.ok) return null;

  const data = (await res.json()) as {
    found?: boolean;
    title?: string;
    description?: string;
    image?: string | null;
    themeColor?: string | null;
  };

  if (!data.found || !data.title) return null;

  return {
    title: data.title,
    description: data.description ?? "",
    image: data.image ?? null,
    themeColor: data.themeColor ?? null,
  };
}

export async function buildPwaManifestResponse(
  request: Request,
): Promise<Response> {
  const url = new URL(request.url);
  const origin = url.origin;
  const referer = request.headers.get("referer");
  const slug = resolveSlugFromRequest(url, referer);
  const logoVersion = url.searchParams.get("v");

  let manifest;
  if (!slug) {
    manifest = buildPlatformManifest(origin);
  } else {
    const convexSite = getConvexSiteBaseUrl();
    if (!convexSite) {
      manifest = buildPlatformManifest(origin);
    } else {
      const preview = await fetchCtPreview(convexSite, slug);
      manifest = preview
        ? buildCtManifest(origin, slug, preview, logoVersion)
        : buildPlatformManifest(origin);
    }
  }

  const cacheControl = slug
    ? logoVersion
      ? "public, max-age=60, s-maxage=300, must-revalidate"
      : "public, max-age=60, s-maxage=300"
    : "public, max-age=300, s-maxage=3600";

  return new Response(JSON.stringify(manifest), {
    status: 200,
    headers: {
      "Content-Type": "application/manifest+json; charset=utf-8",
      "Cache-Control": cacheControl,
      "X-PWA-Manifest": slug ? "ct" : "platform",
    },
  });
}

export default async function handler(request: Request): Promise<Response> {
  return buildPwaManifestResponse(request);
}
