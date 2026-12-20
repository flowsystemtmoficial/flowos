import { NextResponse } from "next/server";
import type { NextRequest } from "next/server";

const OPEM_PREFIX = "/on-itapipoca";
const OPEM_HOSTS = new Set(["openitapipoca.com.br", "www.openitapipoca.com.br"]);
const GROWTH_RESTAURANTE_PREFIX = "/growth-restaurante";
const GROWTH_RESTAURANTE_HOSTS = new Set(["chefgrowth.fgaos.com.br"]);
const SITES_STATUS_URL =
  process.env.PAGINA_SITES_API_URL || "https://api.fgaos.com.br/api/pagina/sites";

function isOpemHost(hostname: string): boolean {
  return OPEM_HOSTS.has(hostname.toLowerCase());
}

// ── ImobGrowth: domínio próprio do corretor → /imoveis/<slug> ──
const IMOB_DOMAINS_URL =
  process.env.IMOB_DOMAINS_API_URL || "https://api.fgaos.com.br/api/imobgrowth/public/domains";

/** Hosts nossos nunca são domínio de cliente: evita a consulta à API no tráfego normal. */
function isPlatformHost(hostname: string): boolean {
  const h = hostname.toLowerCase();
  return (
    h === "localhost" ||
    /^\d+\.\d+\.\d+\.\d+$/.test(h) ||
    h === "fgaos.com.br" ||
    h.endsWith(".fgaos.com.br") ||
    h.endsWith(".vercel.app") ||
    OPEM_HOSTS.has(h)
  );
}

// Cache em memória de melhor esforço (o runtime do Proxy pode não compartilhar estado entre requisições).
let imobDomainsCache: { at: number; map: Map<string, string> } | null = null;

async function getImobSlugForHost(hostname: string): Promise<string | null> {
  const host = hostname.toLowerCase().replace(/^www\./, "");
  if (!imobDomainsCache || Date.now() - imobDomainsCache.at > 60_000) {
    const ctrl = new AbortController();
    const timer = setTimeout(() => ctrl.abort(), 1500);
    try {
      const res = await fetch(IMOB_DOMAINS_URL, { cache: "no-store", signal: ctrl.signal });
      if (res.ok) {
        const data = (await res.json()) as { domains?: { host?: string; slug?: string }[] };
        const map = new Map<string, string>();
        for (const d of data.domains || []) {
          if (d.host && d.slug) map.set(String(d.host).toLowerCase(), String(d.slug));
        }
        imobDomainsCache = { at: Date.now(), map };
      }
    } catch {
      // API indisponível: mantém o cache anterior (se houver)
    } finally {
      clearTimeout(timer);
    }
  }
  return imobDomainsCache?.map.get(host) ?? null;
}

async function getDisabledPaths(): Promise<string[]> {
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), 1500);
  try {
    const res = await fetch(SITES_STATUS_URL, {
      next: { revalidate: 30 },
      signal: ctrl.signal,
    });
    if (!res.ok) return [];
    const data = (await res.json()) as { disabledPaths?: unknown };
    if (!Array.isArray(data.disabledPaths)) return [];
    return data.disabledPaths.map((x) => String(x));
  } catch {
    return [];
  } finally {
    clearTimeout(timer);
  }
}

export async function proxy(request: NextRequest) {
  const { pathname } = request.nextUrl;

  if (pathname !== "/site-indisponivel") {
    const disabledPaths = await getDisabledPaths();
    const isDisabled = disabledPaths.some(
      (p) => pathname === p || pathname.startsWith(`${p}/`),
    );
    if (isDisabled) {
      const url = request.nextUrl.clone();
      url.pathname = "/site-indisponivel";
      return NextResponse.rewrite(url);
    }
  }

  const requestHost = (
    request.headers.get("x-forwarded-host") ||
    request.headers.get("host") ||
    request.nextUrl.hostname
  )
    .split(",")[0]
    .trim()
    .split(":")[0];

  if (requestHost && !isPlatformHost(requestHost)) {
    const imobSlug = await getImobSlugForHost(requestHost);
    if (imobSlug) {
      const prefix = `/imoveis/${imobSlug}`;
      // Link antigo com o caminho completo no domínio próprio → caminho curto.
      if (pathname === prefix || pathname.startsWith(`${prefix}/`)) {
        const url = request.nextUrl.clone();
        url.pathname = pathname.slice(prefix.length) || "/";
        return NextResponse.redirect(url);
      }
      const url = request.nextUrl.clone();
      url.pathname = pathname === "/" ? prefix : `${prefix}${pathname}`;
      const requestHeaders = new Headers(request.headers);
      requestHeaders.set("x-imob-base", ""); // links do catálogo ficam relativos à raiz do domínio
      return NextResponse.rewrite(url, { request: { headers: requestHeaders } });
    }
  }

  // Growth Restaurante: subdomínio dedicado → /growth-restaurante (o caminho completo redireciona para o curto).
  if (GROWTH_RESTAURANTE_HOSTS.has(request.nextUrl.hostname.toLowerCase())) {
    if (pathname === GROWTH_RESTAURANTE_PREFIX || pathname.startsWith(`${GROWTH_RESTAURANTE_PREFIX}/`)) {
      const url = request.nextUrl.clone();
      url.pathname = pathname.slice(GROWTH_RESTAURANTE_PREFIX.length) || "/";
      return NextResponse.redirect(url);
    }
    const url = request.nextUrl.clone();
    url.pathname = pathname === "/" ? GROWTH_RESTAURANTE_PREFIX : `${GROWTH_RESTAURANTE_PREFIX}${pathname}`;
    return NextResponse.rewrite(url);
  }

  if (!isOpemHost(request.nextUrl.hostname)) {
    return NextResponse.next();
  }

  // Rotas globais FGA (não são páginas do evento OPEN)
  if (
    pathname === "/baixar" ||
    pathname.startsWith("/baixar/") ||
    pathname === "/app-download" ||
    pathname.startsWith("/app-download/")
  ) {
    return NextResponse.next();
  }

  if (pathname === OPEM_PREFIX || pathname.startsWith(`${OPEM_PREFIX}/`)) {
    const url = request.nextUrl.clone();
    url.pathname = pathname.slice(OPEM_PREFIX.length) || "/";
    return NextResponse.redirect(url);
  }

  const url = request.nextUrl.clone();
  url.pathname = pathname === "/" ? OPEM_PREFIX : `${OPEM_PREFIX}${pathname}`;
  return NextResponse.rewrite(url);
}

export const config = {
  matcher: [
    "/((?!api|_next/static|_next/image|assets|downloads|images|alunos|favicon.ico|robots.txt|sitemap.xml|.*\\..*).*)",
  ],
};
