import { next } from "@vercel/functions";

const SOCIAL_BOT_UA =
  /facebookexternalhit|Facebot|Twitterbot|LinkedInBot|WhatsApp|Slackbot|TelegramBot|Discordbot/i;

function isCtCustomHost(host: string): boolean {
  const hostname = host.split(":")[0].toLowerCase().trim();
  if (hostname === "localhost" || hostname.endsWith(".localhost")) return false;
  if (hostname.endsWith(".vercel.app")) return false;
  if (hostname.endsWith("fightflowtm.com.br")) {
    const parts = hostname.split(".");
    if (parts.length < 4) return false;
    const sub = parts[0];
    return !!sub && sub !== "www" && sub !== "admin" && sub !== "app";
  }
  return true;
}

export default async function middleware(request: Request) {
  const pathname = new URL(request.url).pathname;
  if (/\.[a-zA-Z0-9]+$/.test(pathname)) {
    return next();
  }

  const userAgent = request.headers.get("user-agent") ?? "";
  if (!SOCIAL_BOT_UA.test(userAgent)) {
    return next();
  }

  const host = request.headers.get("host") ?? "";
  if (!isCtCustomHost(host)) {
    return next();
  }

  const apiUrl = new URL("/api/social-preview-html", request.url);
  apiUrl.searchParams.set("pageUrl", request.url);
  apiUrl.searchParams.set("host", host);

  let res: Response;
  try {
    res = await fetch(apiUrl.toString());
  } catch {
    return next();
  }

  const previewKind = res.headers.get("x-social-preview");
  if (!res.ok || (previewKind !== "unidade" && previewKind !== "product")) {
    return next();
  }

  const html = await res.text();
  const headers = new Headers(res.headers);
  headers.set("X-Social-Preview", previewKind === "product" ? "fitflow-product" : "fitflow-unidade");

  return new Response(html, {
    status: 200,
    headers,
  });
}

export const config = {
  matcher: [
    "/((?!api/|assets/|favicon\\.svg|logo\\.svg|robots\\.txt|sw\\.js|manifest\\.webmanifest|apple-touch-icon\\.png).*)",
  ],
};
