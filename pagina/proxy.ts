import { NextResponse } from "next/server";
import type { NextRequest } from "next/server";

const OPEM_PREFIX = "/on-itapipoca";
const OPEM_HOSTS = new Set(["openitapipoca.com.br", "www.openitapipoca.com.br"]);

function isOpemHost(hostname: string): boolean {
  return OPEM_HOSTS.has(hostname.toLowerCase());
}

export function proxy(request: NextRequest) {
  if (!isOpemHost(request.nextUrl.hostname)) {
    return NextResponse.next();
  }

  const { pathname } = request.nextUrl;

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
