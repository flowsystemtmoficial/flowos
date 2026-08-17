export const config = {
  runtime: "edge",
};

import {
  fetchCtBrandFromHost,
  isHttpImageUrl,
  resolveCtDomainFromHost,
} from "../lib/ct-host-preview.js";

export async function buildCtSplashResponse(
  request: Request,
): Promise<Response> {
  const url = new URL(request.url);
  const host = request.headers.get("host") || url.host;
  const ctQuery = resolveCtDomainFromHost(host);

  if (!ctQuery) {
    return new Response(JSON.stringify({ found: false }), {
      status: 200,
      headers: {
        "Content-Type": "application/json; charset=utf-8",
        "Cache-Control": "public, max-age=300",
        "Access-Control-Allow-Origin": "*",
        "X-CT-Splash": "fightflow",
      },
    });
  }

  const preview = await fetchCtBrandFromHost(host);

  if (!preview || !isHttpImageUrl(preview.image)) {
    return new Response(JSON.stringify({ found: false }), {
      status: 200,
      headers: {
        "Content-Type": "application/json; charset=utf-8",
        "Cache-Control": "public, max-age=300",
        "Access-Control-Allow-Origin": "*",
        "X-CT-Splash": "fallback",
      },
    });
  }

  return new Response(
    JSON.stringify({
      found: true,
      logoUrl: preview.image,
      name: preview.title,
      themeColor: preview.themeColor ?? undefined,
    }),
    {
      status: 200,
      headers: {
        "Content-Type": "application/json; charset=utf-8",
        "Cache-Control": "public, max-age=300",
        "Access-Control-Allow-Origin": "*",
        "X-CT-Splash": "ct",
      },
    },
  );
}

export default async function handler(request: Request): Promise<Response> {
  return buildCtSplashResponse(request);
}
