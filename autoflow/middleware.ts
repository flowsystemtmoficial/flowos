import { next } from "@vercel/functions";

const MAIN_DOMAIN = "corretorlink.com.br";
const LEGACY_MAIN_DOMAIN = "fightflowtm.com.br";

const SOCIAL_BOT_UA =
  /facebookexternalhit|Facebot|Twitterbot|LinkedInBot|WhatsApp|Slackbot|TelegramBot|Discordbot/i;

const RESERVED_SUBDOMAINS = new Set(["www", "admin", "app"]);

function parseLegacySubdomainRedirect(host: string, pathname: string): string | null {
  const hostname = host.split(":")[0].toLowerCase().trim();

  if (hostname.startsWith("admin.")) {
    const suffix = pathname === "/" ? "/crm" : pathname;
    return `/admin${suffix}`;
  }

  for (const base of [MAIN_DOMAIN, LEGACY_MAIN_DOMAIN, "localhost"]) {
    if (hostname === base || hostname === `www.${base}`) {
      return null;
    }
    if (hostname.endsWith(`.${base}`)) {
      const slug = hostname.slice(0, -(base.length + 1));
      if (!slug || slug.includes(".") || RESERVED_SUBDOMAINS.has(slug)) {
        return null;
      }
      if (pathname === "/" || pathname === "") {
        return `/t/${slug}/login`;
      }
      return `/t/${slug}${pathname}`;
    }
  }

  if (hostname.endsWith(".localhost")) {
    const slug = hostname.replace(/\.localhost$/, "");
    if (!slug || slug.includes(".") || RESERVED_SUBDOMAINS.has(slug)) {
      return null;
    }
    if (pathname === "/" || pathname === "") {
      return `/t/${slug}/login`;
    }
    return `/t/${slug}${pathname}`;
  }

  return null;
}

export default async function middleware(request: Request) {
  const url = new URL(request.url);
  const pathname = url.pathname;

  if (/\.[a-zA-Z0-9]+$/.test(pathname)) {
    return next();
  }

  const host = request.headers.get("host") ?? "";
  const legacyRedirect = parseLegacySubdomainRedirect(host, pathname);
  if (legacyRedirect) {
    const target = new URL(legacyRedirect, url.origin);
    target.search = url.search;
    return Response.redirect(target.toString(), 301);
  }

  const userAgent = request.headers.get("user-agent") ?? "";
  if (!SOCIAL_BOT_UA.test(userAgent)) {
    return next();
  }

  const tenantMatch = pathname.match(/^\/t\/([^/]+)/);
  if (!tenantMatch?.[1]) {
    return next();
  }

  const apiUrl = new URL("/api/social-preview-html", request.url);
  apiUrl.searchParams.set("pageUrl", request.url);
  apiUrl.searchParams.set("slug", tenantMatch[1]);

  let res: Response;
  try {
    res = await fetch(apiUrl.toString());
  } catch {
    return next();
  }

  if (!res.ok || res.headers.get("x-social-preview") !== "ct") {
    return next();
  }

  const html = await res.text();
  const headers = new Headers(res.headers);
  headers.set("X-Social-Preview", "fightflow-ct");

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
