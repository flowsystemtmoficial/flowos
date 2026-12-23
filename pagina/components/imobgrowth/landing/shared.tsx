"use client";

import { createContext, useContext, useEffect, useRef, useState, type ReactNode } from "react";
import { AnimatePresence, motion } from "framer-motion";
import {
  ArrowRight,
  ChevronDown,
  ChevronRight,
  Globe,
  Home,
  Menu,
  Smartphone,
  Sparkles,
  X,
  type LucideIcon,
} from "lucide-react";
import { IMOB_APP_URL, whatsappLink } from "./config";

/* ───────────────────────── Botões ───────────────────────── */

export function CtaButton({ children, href, variant = "primary", className = "" }: {
  children: ReactNode;
  href: string;
  variant?: "primary" | "ghost" | "light";
  className?: string;
}) {
  const external = href.startsWith("http") && !href.includes("imobgrowth.fgaos.com.br");
  const styles = {
    primary:
      "bg-[#0EA5E9] text-white shadow-[0_0_40px_-8px_rgba(14,165,233,0.7)] hover:bg-[#38BDF8]",
    ghost: "border border-white/15 bg-white/5 text-white hover:bg-white/10",
    light: "bg-white text-[#0B1020] hover:bg-white/90",
  }[variant];
  return (
    <a
      href={href}
      {...(external ? { target: "_blank", rel: "noopener noreferrer" } : {})}
      className={`group inline-flex items-center justify-center gap-2 rounded-full px-6 py-3 text-sm font-semibold transition-all ${styles} ${className}`}
    >
      {children}
      <ArrowRight className="h-4 w-4 transition-transform group-hover:translate-x-0.5" />
    </a>
  );
}

export function Eyebrow({ children }: { children: ReactNode }) {
  return (
    <span className="inline-flex items-center gap-2 rounded-full border border-[#0EA5E9]/30 bg-[#0EA5E9]/10 px-3 py-1 text-xs font-semibold uppercase tracking-[0.16em] text-[#7DD3FC]">
      <Sparkles className="h-3.5 w-3.5" />
      {children}
    </span>
  );
}

/* ───────────────────────── Header ───────────────────────── */

type MenuItem = { href: string; icon: LucideIcon; title: string; text: string };
type MenuGroup = { label: string; items: MenuItem[] };
type NavItem = {
  href: string;
  label: string;
  menu?: { groups: MenuGroup[]; footer: { href: string; label: string } };
};

/** Caminhos de produção (host imobgrowth.fgaos.com.br): a landing mora em "/" e as demais páginas em "/produtos", "/planos"… */
const NAV: NavItem[] = [
  {
    href: "/produtos",
    label: "Produtos",
    menu: {
      groups: [
        {
          label: "Vendas",
          items: [
            { href: "/produtos/sites", icon: Globe, title: "ImobGrowth Sites", text: "Site com domínio próprio que gera leads" },
            { href: "/produtos/app", icon: Smartphone, title: "ImobGrowth App", text: "App com a marca da sua imobiliária" },
          ],
        },
      ],
      footer: { href: "/produtos", label: "Ver todos os produtos" },
    },
  },
  { href: "/planos", label: "Planos" },
];

const BrandLogoContext = createContext<string | null>(null);

export function BrandProvider({ logoUrl, children }: { logoUrl: string | null; children: ReactNode }) {
  return <BrandLogoContext.Provider value={logoUrl}>{children}</BrandLogoContext.Provider>;
}

/** Logo da tela de Marca; sem logo salva, a casinha no quadrado em degradê. */
export function BrandMark({ box, icon }: { box: string; icon: string }) {
  const logoUrl = useContext(BrandLogoContext);
  if (logoUrl) {
    // eslint-disable-next-line @next/next/no-img-element
    return <img src={logoUrl} alt="" className={`${box} object-contain`} />;
  }
  return (
    <span className={`grid ${box} place-items-center bg-gradient-to-br from-[#0EA5E9] to-[#7C3AED]`}>
      <Home className={`${icon} text-white`} />
    </span>
  );
}

function DropdownPanel({ menu, onNavigate }: { menu: NonNullable<NavItem["menu"]>; onNavigate: () => void }) {
  return (
    <div className="w-[340px] rounded-2xl border border-white/10 bg-[#16171F] p-2 shadow-[0_24px_60px_-12px_rgba(0,0,0,0.7)] backdrop-blur-xl">
      {menu.groups.map((g) => (
        <div key={g.label} className="pb-1">
          <p className="px-3 pb-1.5 pt-3 font-mono text-[10px] uppercase tracking-[0.18em] text-white/40">{g.label}</p>
          {g.items.map((it) => (
            <a
              key={it.title}
              href={it.href}
              onClick={onNavigate}
              className="group/item flex items-start gap-3 rounded-xl px-3 py-2.5 transition-colors hover:bg-white/[0.06] focus-visible:bg-white/[0.06] focus-visible:outline-none"
            >
              <span className="grid h-9 w-9 shrink-0 place-items-center rounded-lg border border-white/10 bg-white/[0.04] text-white/75 transition-colors group-hover/item:border-[#0EA5E9]/40 group-hover/item:text-[#38BDF8]">
                <it.icon className="h-4 w-4" />
              </span>
              <span>
                <span className="block text-sm font-semibold text-white">{it.title}</span>
                <span className="block text-xs text-white/50">{it.text}</span>
              </span>
            </a>
          ))}
        </div>
      ))}
      <div className="mx-2 mt-1 border-t border-white/10 pt-1">
        <a
          href={menu.footer.href}
          onClick={onNavigate}
          className="flex items-center gap-1 rounded-lg px-1 py-3 text-xs font-semibold text-[#38BDF8] hover:text-[#7DD3FC]"
        >
          {menu.footer.label} <ChevronRight className="h-3.5 w-3.5" />
        </a>
      </div>
    </div>
  );
}

function DesktopNav() {
  const [active, setActive] = useState<string | null>(null);
  const closeTimer = useRef<ReturnType<typeof setTimeout> | null>(null);
  const navRef = useRef<HTMLElement>(null);
  // Menu aberto pelo hover: o clique seguinte no mesmo botão não deve fechá-lo.
  const hoverOpened = useRef(false);

  const cancelClose = () => {
    if (closeTimer.current) clearTimeout(closeTimer.current);
  };
  const scheduleClose = () => {
    cancelClose();
    closeTimer.current = setTimeout(() => setActive(null), 140);
  };

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => e.key === "Escape" && setActive(null);
    const onClick = (e: MouseEvent) => {
      if (navRef.current && !navRef.current.contains(e.target as Node)) setActive(null);
    };
    document.addEventListener("keydown", onKey);
    document.addEventListener("mousedown", onClick);
    return () => {
      document.removeEventListener("keydown", onKey);
      document.removeEventListener("mousedown", onClick);
      cancelClose();
    };
  }, []);

  return (
    <nav ref={navRef} className="hidden items-center gap-1 text-sm md:flex" aria-label="Menu principal">
      {NAV.map((n) =>
        n.menu ? (
          <div
            key={n.label}
            className="relative"
            onMouseEnter={() => {
              cancelClose();
              if (active !== n.label) hoverOpened.current = true;
              setActive(n.label);
            }}
            onMouseLeave={scheduleClose}
          >
            <button
              type="button"
              aria-expanded={active === n.label}
              aria-haspopup="true"
              onClick={() => {
                if (hoverOpened.current && active === n.label) {
                  hoverOpened.current = false;
                  return;
                }
                hoverOpened.current = false;
                setActive((v) => (v === n.label ? null : n.label));
              }}
              className={`flex items-center gap-1 rounded-full px-3.5 py-2 transition-colors ${
                active === n.label ? "bg-white/10 text-white" : "text-white/70 hover:text-white"
              }`}
            >
              {n.label}
              <ChevronDown className={`h-3.5 w-3.5 transition-transform ${active === n.label ? "rotate-180" : ""}`} />
            </button>
            <AnimatePresence>
              {active === n.label && (
                <motion.div
                  initial={{ opacity: 0, y: 8, scale: 0.98 }}
                  animate={{ opacity: 1, y: 0, scale: 1 }}
                  exit={{ opacity: 0, y: 6, scale: 0.98 }}
                  transition={{ duration: 0.16, ease: "easeOut" }}
                  className="absolute left-0 top-full z-50 pt-3"
                >
                  <DropdownPanel menu={n.menu} onNavigate={() => setActive(null)} />
                </motion.div>
              )}
            </AnimatePresence>
          </div>
        ) : (
          <a key={n.label} href={n.href} className="rounded-full px-3.5 py-2 text-white/70 transition-colors hover:text-white">
            {n.label}
          </a>
        ),
      )}
    </nav>
  );
}

function MobileNav({ onNavigate }: { onNavigate: () => void }) {
  const [expanded, setExpanded] = useState<string | null>(null);
  return (
    <div className="max-h-[calc(100vh-4rem)] space-y-1 overflow-y-auto border-t border-white/10 px-5 pb-6 pt-3 md:hidden">
      {NAV.map((n) =>
        n.menu ? (
          <div key={n.label}>
            <button
              type="button"
              aria-expanded={expanded === n.label}
              onClick={() => setExpanded((v) => (v === n.label ? null : n.label))}
              className="flex w-full items-center justify-between rounded-lg px-2 py-3 text-base text-white/80"
            >
              {n.label}
              <ChevronDown className={`h-4 w-4 transition-transform ${expanded === n.label ? "rotate-180" : ""}`} />
            </button>
            {expanded === n.label && (
              <div className="pb-2">
                {n.menu.groups.map((g) => (
                  <div key={g.label}>
                    <p className="px-2 pb-1 pt-2 font-mono text-[10px] uppercase tracking-[0.18em] text-white/40">{g.label}</p>
                    {g.items.map((it) => (
                      <a key={it.title} href={it.href} onClick={onNavigate} className="flex items-center gap-3 rounded-lg px-2 py-2.5">
                        <span className="grid h-8 w-8 shrink-0 place-items-center rounded-lg border border-white/10 bg-white/[0.04] text-white/75">
                          <it.icon className="h-4 w-4" />
                        </span>
                        <span>
                          <span className="block text-sm font-semibold text-white">{it.title}</span>
                          <span className="block text-xs text-white/50">{it.text}</span>
                        </span>
                      </a>
                    ))}
                  </div>
                ))}
                <a href={n.menu.footer.href} onClick={onNavigate} className="flex items-center gap-1 px-2 py-2.5 text-xs font-semibold text-[#38BDF8]">
                  {n.menu.footer.label} <ChevronRight className="h-3.5 w-3.5" />
                </a>
              </div>
            )}
          </div>
        ) : (
          <a key={n.label} href={n.href} onClick={onNavigate} className="block rounded-lg px-2 py-3 text-base text-white/80">
            {n.label}
          </a>
        ),
      )}
      <a href={IMOB_APP_URL} className="block rounded-lg px-2 py-3 text-base font-semibold text-white">
        Entrar na minha conta
      </a>
      <CtaButton href={whatsappLink()} className="mt-2 w-full">
        Falar com especialista
      </CtaButton>
    </div>
  );
}

export function Header() {
  const [scrolled, setScrolled] = useState(false);
  const [open, setOpen] = useState(false);
  useEffect(() => {
    const onScroll = () => setScrolled(window.scrollY > 12);
    onScroll();
    window.addEventListener("scroll", onScroll, { passive: true });
    return () => window.removeEventListener("scroll", onScroll);
  }, []);
  return (
    <header
      className={`fixed inset-x-0 top-0 z-50 transition-all ${
        scrolled || open ? "border-b border-white/10 bg-[#070A14]/85 backdrop-blur-xl" : "bg-transparent"
      }`}
    >
      <div className="mx-auto flex h-16 max-w-7xl items-center justify-between px-5 md:h-20">
        {/* <a> de propósito: em produção estas rotas são proxy da Vercel; o <Link> navegaria no roteador da `pagina`. */}
        {/* eslint-disable-next-line @next/next/no-html-link-for-pages */}
        <a href="/" className="flex items-center gap-2 text-white">
          <BrandMark box="h-8 w-8 rounded-lg" icon="h-4 w-4" />
          <span className="text-sm font-extrabold tracking-[0.22em]">IMOBGROWTH</span>
        </a>
        <DesktopNav />
        <div className="hidden items-center gap-3 md:flex">
          <a href={IMOB_APP_URL} className="text-sm font-semibold text-white/80 hover:text-white">
            Entrar
          </a>
          <CtaButton href={whatsappLink()} className="px-5 py-2.5">
            Falar com especialista
          </CtaButton>
        </div>
        <button
          type="button"
          aria-label={open ? "Fechar menu" : "Abrir menu"}
          onClick={() => setOpen((v) => !v)}
          className="grid h-10 w-10 place-items-center rounded-lg text-white md:hidden"
        >
          {open ? <X className="h-5 w-5" /> : <Menu className="h-5 w-5" />}
        </button>
      </div>
      {open && <MobileNav onNavigate={() => setOpen(false)} />}
    </header>
  );
}

export function Footer() {
  return (
    <footer className="border-t border-white/10">
      <div className="mx-auto flex max-w-7xl flex-col items-center justify-between gap-6 px-5 py-10 text-sm text-white/45 md:flex-row">
        <div className="flex items-center gap-2 text-white/80">
          <BrandMark box="h-7 w-7 rounded-lg" icon="h-3.5 w-3.5" />
          <span className="text-xs font-extrabold tracking-[0.22em]">IMOBGROWTH</span>
        </div>
        <nav className="flex flex-wrap justify-center gap-6">
          {NAV.map((n) => (
            <a key={n.label} href={n.href} className="hover:text-white">
              {n.label}
            </a>
          ))}
          <a href={IMOB_APP_URL} className="hover:text-white">
            Entrar
          </a>
        </nav>
        <p className="text-xs uppercase tracking-[0.18em]">Desenvolvido por FGA Group</p>
      </div>
    </footer>
  );
}

/* ───────────────────────── Peças ───────────────────────── */

export function Kicker({ children, color = "#38BDF8" }: { children: ReactNode; color?: string }) {
  return (
    <p className="flex items-center gap-2 font-mono text-[11px] uppercase tracking-[0.2em]" style={{ color }}>
      <span className="h-px w-6" style={{ background: color }} />
      <span className="h-1.5 w-1.5 rounded-full" style={{ background: color }} />
      {children}
    </p>
  );
}

export function Chip({ children, light = false }: { children: ReactNode; light?: boolean }) {
  return (
    <span
      className={`rounded-full border px-3 py-1 text-xs font-medium ${
        light ? "border-[#0B1020]/15 bg-white/60 text-[#0B1020]/70" : "border-white/15 bg-white/[0.04] text-white/75"
      }`}
    >
      {children}
    </span>
  );
}

export function MoreLink({ href, light = false, children = "Saiba mais" }: { href: string; light?: boolean; children?: ReactNode }) {
  const external = href.startsWith("http") && !href.includes("imobgrowth.fgaos.com.br");
  return (
    <a
      href={href}
      {...(external ? { target: "_blank", rel: "noopener noreferrer" } : {})}
      className={`group inline-flex items-center gap-2 rounded-full px-5 py-2.5 text-sm font-semibold transition-colors ${
        light ? "bg-white text-[#0B1020] hover:bg-white/90" : "bg-[#0B1020] text-white hover:bg-[#1A2440]"
      }`}
    >
      {children}
      <span
        className={`grid h-5 w-5 place-items-center rounded-full ${light ? "bg-[#0B1020] text-white" : "bg-white text-[#0B1020]"}`}
      >
        <ArrowRight className="h-3 w-3 transition-transform group-hover:translate-x-0.5" />
      </span>
    </a>
  );
}
