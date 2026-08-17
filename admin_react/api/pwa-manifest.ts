export const config = {
  runtime: "edge",
};

import {
  buildCtManifest,
  buildFightFlowManifest,
} from "../lib/pwa-manifest.js";
import {
  fetchCtPreview,
  getConvexSiteBaseUrl,
  resolveCtDomainFromHost,
} from "../lib/ct-host-preview.js";

export async function buildPwaManifestResponse(
  request: Request,
): Promise<Response> {
  const url = new URL(request.url);
  const host = request.headers.get("host") || url.host;
  const origin = url.origin;
  const ctQuery = resolveCtDomainFromHost(host);

  let manifest;
  if (!ctQuery) {
    manifest = buildFightFlowManifest(origin);
  } else {
    const convexSite = getConvexSiteBaseUrl();
    if (!convexSite) {
      manifest = buildFightFlowManifest(origin);
    } else {
      const preview = await fetchCtPreview(convexSite, ctQuery, host);
      manifest = preview
        ? buildCtManifest(origin, preview)
        : buildFightFlowManifest(origin);
    }
  }

  return new Response(JSON.stringify(manifest), {
    status: 200,
    headers: {
      "Content-Type": "application/manifest+json; charset=utf-8",
      "Cache-Control": "public, max-age=300, s-maxage=3600",
      "X-PWA-Manifest": ctQuery ? "ct" : "fightflow",
    },
  });
}

export default async function handler(request: Request): Promise<Response> {
  return buildPwaManifestResponse(request);
}
