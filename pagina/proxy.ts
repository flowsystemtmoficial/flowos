import { NextResponse } from "next/server";
import type { NextRequest } from "next/server";

// ── Painel /gestao: um código, vários produtos (lib/gestao/product.ts) ──
const MANIFEST_PATH = "/gestao/manifest.webmanifest";
const GESTAO_PRODUCTS = ["chefgrowth", "fightgrowth"];

/** Produto diferente do padrão pedido por domínio (local: chefgrowth.localhost) ou pela Vercel, na query. */
function gestaoProduct(request: NextRequest, host: string): string | null {
  const asked = request.nextUrl.searchParams.get("__produto");
  return GESTAO_PRODUCTS.find((p) => asked === p || host.toLowerCase().startsWith(`${p}.`)) ?? null;
}

const OPEM_PREFIX = "/on-itapipoca";
const OPEM_HOSTS = new Set(["openitapipoca.com.br", "www.openitapipoca.com.br"]);
const SITES_STATUS_URL =
  process.env.PAGINA_SITES_API_URL || "https://api.fgaos.com.br/api/pagina/sites";

function isOpemHost(hostname: string): boolean {
  return OPEM_HOSTS.has(hostname.toLowerCase());
}

// ── ImobGrowth: domínio da plataforma (site comercial, painel, gestão e catálogos) ──
const IMOB_SITE_HOSTS = new Set(["imobgrowthos.com.br", "www.imobgrowthos.com.br"]);

/** Rotas que têm o mesmo caminho no imobgrowthos.com.br e na `pagina/`. */
const IMOB_SAME_PATHS = ["/painel", "/gestao", "/imoveis", "/site-indisponivel", "/baixar", "/app-download"];

const isUnder = (pathname: string, prefix: string) => pathname === prefix || pathname.startsWith(`${prefix}/`);

/** Caminho interno de uma URL do imobgrowthos.com.br: a landing mora em /imobgrowth. */
function imobSitePath(pathname: string): string {
  if (IMOB_SAME_PATHS.some((p) => isUnder(pathname, p)) || LEGACY_FILE.test(pathname)) return pathname;
  return pathname === "/" ? "/imobgrowth" : `/imobgrowth${pathname}`;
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
    IMOB_SITE_HOSTS.has(h) ||
    OPEM_HOSTS.has(h)
  );
}

// Cache em memória de melhor esforço (o runtime do Proxy pode não compartilhar estado entre requisições).
type ImobSite = { slug: string; redirects: Record<string, string> };
let imobDomainsCache: { at: number; map: Map<string, ImobSite>; apps: Set<string> } | null = null;

/** Hosts nossos que nunca são app white-label. `<slug>.fgaos.com.br` pode ser. */
const NOT_APP_HOSTS = new Set(["localhost", "fgaos.com.br", "api.fgaos.com.br", "sites.fgaos.com.br", "imobgrowth.fgaos.com.br", "imobgrowthos.com.br"]);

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

// Cache em memória porque `next.revalidate` do fetch não vale no Proxy.
let disabledCache: { at: number; paths: string[] } = { at: 0, paths: [] };

async function getDisabledPaths(): Promise<string[]> {
  if (Date.now() - disabledCache.at <= 30_000) return disabledCache.paths;
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), 1500);
  let { paths } = disabledCache;
  try {
    const res = await fetch(SITES_STATUS_URL, { cache: "no-store", signal: ctrl.signal });
    if (res.ok) {
      const data = (await res.json()) as { disabledPaths?: unknown };
      if (Array.isArray(data.disabledPaths)) paths = data.disabledPaths.map((x) => String(x));
    }
  } catch {
    // API indisponível: mantém a última lista e tenta de novo em 30s
  } finally {
    clearTimeout(timer);
  }
  disabledCache = { at: Date.now(), paths };
  return paths;
}

export async function proxy(request: NextRequest) {
  const { pathname } = request.nextUrl;

  const requestHost = (
    request.headers.get("x-forwarded-host") ||
    request.headers.get("host") ||
    request.nextUrl.hostname
  )
    .split(",")[0]
    .trim()
    .split(":")[0];

  if (isUnder(pathname, "/gestao")) {
    const product = gestaoProduct(request, requestHost);
    if (product) {
      const headers = new Headers(request.headers);
      headers.set("x-gestao-produto", product);
      return NextResponse.next({ request: { headers } });
    }
    // Só entrou no matcher pelos outros produtos: nos demais domínios segue como arquivo, sem reescrita.
    if (pathname === MANIFEST_PATH) return NextResponse.next();
  }

  // Arquivos de SEO só mudam no ImobGrowth e em domínio próprio de corretor; nos demais hosts seguem como estão.
  const isSeoFile = pathname === "/sitemap.xml" || pathname === "/robots.txt";
  const isImobSite = IMOB_SITE_HOSTS.has(requestHost.toLowerCase());
  const targetPath = isImobSite ? imobSitePath(pathname) : pathname;

  // A checagem usa o caminho interno: no imobgrowthos.com.br, "/" é /imobgrowth.
  // O /gestao é o painel interno, não um site de cliente: não passa pela checagem.
  if (pathname !== "/site-indisponivel" && !isUnder(targetPath, "/gestao")) {
    const disabledPaths = await getDisabledPaths();
    if (disabledPaths.some((p) => isUnder(targetPath, p))) {
      const url = request.nextUrl.clone();
      url.pathname = "/site-indisponivel";
      const response = NextResponse.rewrite(url);
      // A tela consulta este header para recarregar quando o site voltar.
      response.headers.set("x-site-indisponivel", "1");
      return response;
    }
  }

  if (isImobSite) {
    // O app Flutter web morava em /app; o navegador mantém o `#/...` no redirecionamento.
    if (isUnder(pathname, "/app")) return NextResponse.redirect(new URL("/painel", request.url));
    // Endereço interno digitado ou indexado → caminho curto.
    if (!isSeoFile && isUnder(pathname, "/imobgrowth")) {
      const url = request.nextUrl.clone();
      url.pathname = pathname.slice("/imobgrowth".length) || "/";
      return NextResponse.redirect(url, 308);
    }
    if (targetPath === pathname) return NextResponse.next();
    const url = request.nextUrl.clone();
    url.pathname = targetPath;
    return NextResponse.rewrite(url);
  }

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
      // Painel do cliente no domínio do site: /app na barra de endereço, /painel por dentro.
      if (isUnder(pathname, "/app")) {
        const url = request.nextUrl.clone();
        url.pathname = `/painel${pathname.slice("/app".length)}`;
        return NextResponse.rewrite(url);
      }
      // Os links internos apontam para /painel.
      if (isUnder(pathname, "/painel")) {
        const url = request.nextUrl.clone();
        url.pathname = `/app${pathname.slice("/painel".length)}`;
        return NextResponse.redirect(url);
      }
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
    "/gestao/manifest.webmanifest",
    "/(.*\\.(?:php|asp|aspx|htm|html))",
    "/((?!api|_next/static|_next/image|assets|downloads|images|alunos|favicon.ico|robots.txt|sitemap.xml|.*\\..*).*)",
  ],
};
