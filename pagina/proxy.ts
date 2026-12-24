import { NextResponse } from "next/server";
import type { NextRequest } from "next/server";

const OPEM_PREFIX = "/on-itapipoca";
const OPEM_HOSTS = new Set(["openitapipoca.com.br", "www.openitapipoca.com.br"]);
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
type ImobSite = { slug: string; redirects: Record<string, string> };
let imobDomainsCache: { at: number; map: Map<string, ImobSite>; apps: Set<string> } | null = null;

/** Hosts nossos que nunca são app white-label. `<slug>.fgaos.com.br` pode ser. */
const NOT_APP_HOSTS = new Set(["localhost", "fgaos.com.br", "api.fgaos.com.br", "sites.fgaos.com.br", "imobgrowth.fgaos.com.br"]);

/** Endereços de sites antigos (PHP, ASP, HTML) que podem ter redirecionamento cadastrado. */
const LEGACY_FILE = /\.(php|aspx?|html?)$/i;

async function loadImobDomains() {
  if (!imobDomainsCache || Date.now() - imobDomainsCache.at > 60_000) {
    const ctrl = new AbortController();
    const timer = setTimeout(() => ctrl.abort(), 1500);
    try {
      const res = await fetch(IMOB_DOMAINS_URL, { cache: "no-store", signal: ctrl.signal });
      if (res.ok) {
        const data = (await res.json()) as {
          domains?: { host?: string; slug?: string; redirects?: Record<string, string> }[];
          apps?: { host?: string }[];
        };
        const map = new Map<string, ImobSite>();
        for (const d of data.domains || []) {
          if (d.host && d.slug) {
            map.set(String(d.host).toLowerCase(), { slug: String(d.slug), redirects: d.redirects || {} });
          }
        }
        const apps = new Set((data.apps || []).map((a) => String(a.host || "").toLowerCase()));
        imobDomainsCache = { at: Date.now(), map, apps };
      }
    } catch {
      // API indisponível: mantém o cache anterior (se houver)
    } finally {
      clearTimeout(timer);
    }
  }
  return imobDomainsCache;
}

const bareHost = (hostname: string) => hostname.toLowerCase().replace(/^www\./, "");

async function getImobSiteForHost(hostname: string): Promise<ImobSite | null> {
  return (await loadImobDomains())?.map.get(bareHost(hostname)) ?? null;
}

async function isImobAppHost(hostname: string): Promise<boolean> {
  const host = bareHost(hostname);
  if (NOT_APP_HOSTS.has(host) || OPEM_HOSTS.has(host) || host.endsWith(".vercel.app") || /^[\d.]+$/.test(host)) return false;
  return (await loadImobDomains())?.apps.has(host) ?? false;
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

  // Arquivos de SEO só mudam em domínio próprio de corretor; nos demais hosts seguem como estão.
  const isSeoFile = pathname === "/sitemap.xml" || pathname === "/robots.txt";

  const requestHost = (
    request.headers.get("x-forwarded-host") ||
    request.headers.get("host") ||
    request.nextUrl.hostname
  )
    .split(",")[0]
    .trim()
    .split(":")[0];

  // Domínio do app white-label do ImobGrowth: a raiz abre o painel do cliente.
  if (pathname === "/" && requestHost && (await isImobAppHost(requestHost))) {
    return NextResponse.redirect(new URL("/painel", request.url));
  }

  if (requestHost && !isPlatformHost(requestHost)) {
    const site = await getImobSiteForHost(requestHost);
    if (site) {
      // Link do site antigo do corretor → página nova (só caminhos do próprio domínio).
      const clean = pathname.replace(/(?!^)\/+$/, "");
      const moved = [`${clean}${request.nextUrl.search}`, clean].find((k) => Object.hasOwn(site.redirects, k));
      if (moved !== undefined) {
        return NextResponse.redirect(new URL(site.redirects[moved], request.url), 301);
      }
      if (LEGACY_FILE.test(pathname)) return NextResponse.next();
      const prefix = `/imoveis/${site.slug}`;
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

  // Arquivos antigos só interessam em domínio de corretor; nos demais seguem como arquivos estáticos.
  if (isSeoFile || LEGACY_FILE.test(pathname) || !isOpemHost(request.nextUrl.hostname)) {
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
    "/sitemap.xml",
    "/robots.txt",
    "/(.*\\.(?:php|asp|aspx|htm|html))",
    "/((?!api|_next/static|_next/image|assets|downloads|images|alunos|favicon.ico|robots.txt|sitemap.xml|.*\\..*).*)",
  ],
};
