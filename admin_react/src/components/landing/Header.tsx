import { useEffect, useState, type ReactNode } from "react";
import { Link, useLocation } from "wouter";
import { Menu, X, Flame, User } from "lucide-react";
import { Button } from "@/components/ui/button";
import { TRIBO_PUBLIC_PATH } from "@/lib/triboRoutes";
import { cn } from "@/lib/utils";
import { getAppFlutterUrl } from "@/lib/appFlutterUrl";

const baseLinks = [
  { href: "#modalidades", label: "Modalidades" },
  { href: "#sobre", label: "Sobre" },
  { href: "#horarios", label: "Horários" },
  { href: "#planos", label: "Planos" },
  { href: TRIBO_PUBLIC_PATH, label: "Tribo" },
  { href: "/eventos", label: "Eventos" },
  { href: "/loja", label: "Loja" },
  { href: "#contato", label: "Contato" },
];

const triboPageLinks = [
  { href: "#mestres", label: "Mestres" },
  { href: "#lutadores", label: "Lutadores" },
  { href: "#apoiadores", label: "Apoiadores" },
  { href: "/", label: "Site" },
];

interface HeaderProps {
  ctName?: string;
  logoUrl?: string;
  homeHref?: string;
  navVariant?: "landing" | "tribo";
  showComunidade?: boolean;
  showTriboLink?: boolean;
  showEventsLink?: boolean;
  showStoreLink?: boolean;
  showExperimentalCta?: boolean;
  trailingActions?: ReactNode;
}

function isNavLinkActive(href: string, pathname: string): boolean {
  if (!href.startsWith("/")) return false;
  if (href === "/loja") {
    return pathname === "/loja" || pathname.startsWith("/loja/");
  }
  if (href === "/eventos") {
    return pathname === "/eventos" || pathname.startsWith("/eventos/");
  }
  if (href === TRIBO_PUBLIC_PATH) {
    return pathname === TRIBO_PUBLIC_PATH || pathname.startsWith(`${TRIBO_PUBLIC_PATH}/`);
  }
  return pathname === href || pathname.startsWith(`${href}/`);
}

export function Header({
  ctName,
  logoUrl,
  homeHref = "#hero",
  navVariant = "landing",
  showComunidade = false,
  showTriboLink = true,
  showEventsLink = true,
  showStoreLink = false,
  showExperimentalCta = true,
  trailingActions,
}: HeaderProps) {
  const [location] = useLocation();
  const links =
    navVariant === "tribo"
      ? triboPageLinks
      : baseLinks
          .filter((l) => (showComunidade && showTriboLink) || l.href !== TRIBO_PUBLIC_PATH)
          .filter((l) => showEventsLink || l.href !== "/eventos")
          .filter((l) => showStoreLink || l.href !== "/loja");
  const [scrolled, setScrolled] = useState(false);
  const [open, setOpen] = useState(false);

  useEffect(() => {
    const onScroll = () => setScrolled(window.scrollY > 20);
    onScroll();
    window.addEventListener("scroll", onScroll);
    return () => window.removeEventListener("scroll", onScroll);
  }, []);

  return (
    <header
      className={`fixed top-0 left-0 right-0 z-50 transition-all duration-300 ${
        scrolled ? "bg-background/85 backdrop-blur-xl border-b border-border/60" : "bg-transparent"
      }`}
    >
      <div className="container mx-auto flex items-center justify-between px-6 py-4 gap-4">
        {homeHref.startsWith("/") ? (
          <Link href={homeHref} className="flex items-center gap-2.5 group min-w-0 shrink">
            {logoUrl ? (
              <img src={logoUrl} alt={ctName} className="h-9 w-auto object-contain shrink-0" />
            ) : (
              <span className="grid place-items-center w-9 h-9 rounded-md bg-linear-to-br from-primary to-(--gold-glow) text-primary-foreground shadow-glow shrink-0">
                <Flame className="w-5 h-5" />
              </span>
            )}
            <span className="font-display text-base lg:text-lg tracking-wider uppercase truncate">
              {ctName || "Unidade VANGUARDA"}
            </span>
          </Link>
        ) : (
          <a href={homeHref} className="flex items-center gap-2.5 group min-w-0 shrink">
            {logoUrl ? (
              <img src={logoUrl} alt={ctName} className="h-9 w-auto object-contain shrink-0" />
            ) : (
              <span className="grid place-items-center w-9 h-9 rounded-md bg-linear-to-br from-primary to-(--gold-glow) text-primary-foreground shadow-glow shrink-0">
                <Flame className="w-5 h-5" />
              </span>
            )}
            <span className="font-display text-base lg:text-lg tracking-wider uppercase truncate">
              {ctName || "Unidade VANGUARDA"}
            </span>
          </a>
        )}

        <nav
          className={cn(
            "hidden shrink-0",
            navVariant === "tribo" ? "md:flex" : "xl:flex",
            "items-center gap-4 lg:gap-6",
          )}
        >
          {links.map((l) => {
            const isActive = isNavLinkActive(l.href, location);
            const linkClass = cn(
              "text-xs font-bold uppercase tracking-widest transition-colors relative",
              "after:absolute after:left-0 after:-bottom-1 after:h-px after:bg-primary after:transition-all",
              isActive
                ? "text-primary after:w-full"
                : "text-muted-foreground hover:text-primary after:w-0 hover:after:w-full",
            );
            return l.href.startsWith("/") ? (
              <Link
                key={l.href}
                href={l.href}
                className={linkClass}
                aria-current={isActive ? "page" : undefined}
              >
                {l.label}
              </Link>
            ) : (
              <a key={l.href} href={l.href} className={linkClass}>
                {l.label}
              </a>
            );
          })}
        </nav>

        <div
          className={cn(
            "hidden items-center gap-4 shrink-0",
            navVariant === "tribo" ? "md:flex" : "lg:flex",
          )}
        >
          {trailingActions}
          <Button
            asChild
            variant="secondary"
            size="sm"
            className="h-10 px-5 font-bold uppercase tracking-widest text-[10px] bg-muted hover:bg-muted/80 text-muted-foreground shadow-sm transition-transform hover:scale-105 active:scale-95 cursor-pointer"
          >
            <a href={getAppFlutterUrl("/login")} className="flex items-center">
              <User className="w-3.5 h-3.5 mr-2" />
              Acessar
            </a>
          </Button>
          {showExperimentalCta ? (
            <Button
              asChild
              size="sm"
              className="h-10 px-6 font-bold uppercase tracking-widest text-[10px] shadow-glow transition-transform hover:scale-105 active:scale-95"
            >
              <a href="#cta">Aula Experimental</a>
            </Button>
          ) : null}
        </div>

        <div
          className={cn(
            "flex items-center gap-1 shrink-0",
            navVariant === "tribo" ? "md:hidden" : "lg:hidden",
          )}
        >
          {trailingActions}
          <button
            aria-label="Abrir menu"
            className="p-2 text-foreground"
            onClick={() => setOpen((v) => !v)}
          >
            {open ? <X /> : <Menu />}
          </button>
        </div>
      </div>

      {open && (
        <div
          className={cn(
            "border-t border-border/60 bg-background/95 backdrop-blur-xl",
            navVariant === "tribo" ? "md:hidden" : "lg:hidden",
          )}
        >
          <nav className="container mx-auto flex flex-col px-6 py-4 gap-1">
            {links.map((l) => {
              const isActive = isNavLinkActive(l.href, location);
              const mobileLinkClass = cn(
                "py-3 text-base font-medium transition",
                isActive
                  ? "text-primary font-semibold"
                  : "text-muted-foreground hover:text-foreground",
              );
              return l.href.startsWith("/") ? (
                <Link
                  key={l.href}
                  href={l.href}
                  className={mobileLinkClass}
                  aria-current={isActive ? "page" : undefined}
                  onClick={() => setOpen(false)}
                >
                  {l.label}
                </Link>
              ) : (
                <a
                  key={l.href}
                  href={l.href}
                  onClick={() => setOpen(false)}
                  className={mobileLinkClass}
                >
                  {l.label}
                </a>
              );
            })}
            <Button
              asChild
              variant="outline"
              className="mt-3 bg-transparent"
              onClick={() => setOpen(false)}
            >
              <a href={getAppFlutterUrl("/login")} className="flex items-center">
                <User className="w-4 h-4 mr-2" /> Acessar
              </a>
            </Button>
            {showExperimentalCta ? (
              <Button asChild className="mt-2" onClick={() => setOpen(false)}>
                <a href="#cta">Aula Experimental</a>
              </Button>
            ) : null}
          </nav>
        </div>
      )}
    </header>
  );
}
