"use client";

import { useEffect, useRef, useState, useSyncExternalStore } from "react";
import { AnimatePresence, motion } from "framer-motion";
import { ChevronDown, CircleUser, Flame, Menu, Smartphone, X } from "lucide-react";
import { DISPLAY } from "./theme";

type MenuKey = "sistemas" | "solucoes";

type MenuItem = { label: string; href?: string };
type Featured = { title: string; text: string; href: string; badge: string; icon: "flame" | "phone" | "dash" };
type MenuDef = { label: string; featured: Featured[]; allTitle: string; all: MenuItem[] };

/** Mega-menus. Só os itens com `href` são links; os demais aparecem "em breve". */
export const MENUS: Record<MenuKey, MenuDef> = {
  sistemas: {
    label: "Sistemas",
    allTitle: "Nossos sistemas",
    featured: [
      {
        title: "Para churrascaria",
        text: "Mesas, comandas e faturamento num só sistema.",
        href: "/sistemas/churrascaria",
        badge: "Sistema",
        icon: "flame",
      },
    ],
    all: [
      { label: "Sistema para churrascaria", href: "/sistemas/churrascaria" },
      { label: "Sistema para restaurantes" },
      { label: "Sistema para delivery" },
      { label: "Sistema para pizzaria" },
      { label: "Sistema para hamburgueria" },
      { label: "Sistema para cafeteria" },
      { label: "Sistema para pastelaria" },
      { label: "Sistema para restaurante japonês" },
      { label: "Sistema para lanchonete" },
      { label: "Sistema para padaria" },
      { label: "Sistema para sorveteria" },
      { label: "Sistema para bar, pub e cervejaria" },
    ],
  },
  solucoes: {
    label: "Soluções",
    allTitle: "Nossas soluções",
    featured: [
      {
        title: "App do Garçom",
        text: "Comanda no celular, direto da mesa, sem papel e sem correria.",
        href: "/solucoes/app-do-garcom",
        badge: "Soluções",
        icon: "phone",
      },
      {
        title: "Painel de Gestão",
        text: "Financeiro, relatórios e estoque no painel web do dono.",
        href: "/solucoes/app-de-gestao",
        badge: "Soluções",
        icon: "dash",
      },
    ],
    all: [
      { label: "App do Garçom", href: "/solucoes/app-do-garcom" },
      { label: "Painel de Gestão", href: "/solucoes/app-de-gestao" },
    ],
  },
};

/** Painel do dono (/app) e app do garçom (/garcom), no domínio da ChefGrowth. */
const LOGIN_HREF = "/app";
const WAITER_HREF = "/garcom#/login";

const MENU_KEYS: MenuKey[] = ["sistemas", "solucoes"];

/**
 * Na raiz do domínio próprio (chefgrowth.fgaos.com.br) o site fica em "/"; direto na página (dev, Vercel)
 * ele fica em "/growth-restaurante". Os links precisam respeitar os dois.
 */
const noopSubscribe = () => () => {};
export function useBase() {
  return useSyncExternalStore(
    noopSubscribe,
    () => (window.location.pathname.startsWith("/growth-restaurante") ? "/growth-restaurante" : ""),
    () => "",
  );
}

function FeaturedIcon({ icon }: { icon: Featured["icon"] }) {
  const cls = "size-7";
  if (icon === "phone") return <Smartphone className={cls} aria-hidden />;
  if (icon === "dash")
    return (
      <svg viewBox="0 0 24 24" className={cls} fill="none" stroke="currentColor" strokeWidth="2" aria-hidden>
        <path d="M4 20V10M10 20V4M16 20v-7M22 20H2" strokeLinecap="round" />
      </svg>
    );
  return <Flame className={cls} aria-hidden />;
}

export function SiteNav({ ctaHref }: { ctaHref: string }) {
  const base = useBase();
  const [open, setOpen] = useState<MenuKey | null>(null); // painel desktop aberto
  const [mobile, setMobile] = useState(false);
  const wrap = useRef<HTMLElement>(null);
  const closeTimer = useRef<ReturnType<typeof setTimeout> | undefined>(undefined);
  const justHovered = useRef(false);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") {
        setOpen(null);
        setMobile(false);
      }
    };
    const onClick = (e: MouseEvent) => {
      if (wrap.current && !wrap.current.contains(e.target as Node)) setOpen(null);
    };
    document.addEventListener("keydown", onKey);
    document.addEventListener("mousedown", onClick);
    return () => {
      document.removeEventListener("keydown", onKey);
      document.removeEventListener("mousedown", onClick);
    };
  }, []);

  const hoverOpen = (k: MenuKey) => {
    clearTimeout(closeTimer.current);
    if (open !== k) {
      justHovered.current = true;
      setTimeout(() => (justHovered.current = false), 600);
    }
    setOpen(k);
  };
  const hoverClose = () => {
    closeTimer.current = setTimeout(() => setOpen(null), 140);
  };
  // No desktop o hover já abriu o painel: um clique logo em seguida não pode fechá-lo.
  const toggle = (k: MenuKey) => {
    if (open === k && justHovered.current) return;
    setOpen((cur) => (cur === k ? null : k));
  };

  const links = [
    ["Recursos", `${base}/recursos`],
    ["Planos e preços", `${base}/planos`],
    ["Suporte", `${base}/suporte`],
  ];
  const current = open ? MENUS[open] : null;
  // Já na home: "Início" só rola ao topo, sem recarregar.
  const goHome = (e: React.MouseEvent) => {
    const p = window.location.pathname.replace(/\/$/, "");
    if (p === base) {
      e.preventDefault();
      window.scrollTo({ top: 0, behavior: "smooth" });
      setMobile(false);
    }
  };

  return (
    <header ref={wrap} className="fixed inset-x-0 top-0 z-40 mx-auto mt-4 max-w-6xl px-3">
      <div className="flex items-center justify-between rounded-full border border-white/10 bg-black/50 px-5 py-3 backdrop-blur-xl">
        <a href={`${base}/`} className="flex items-center gap-2 text-lg tracking-wide" style={DISPLAY}>
          <span className="grid size-8 place-items-center rounded-full bg-[rgb(var(--gr))] text-black">
            <Flame className="size-4" aria-hidden />
          </span>
          CHEFGROWTH
        </a>

        <nav className="hidden items-center gap-2 whitespace-nowrap text-sm font-semibold text-white/70 lg:mx-4 lg:flex xl:gap-4" aria-label="Principal">
          <a href={`${base}/`} onClick={goHome} className="px-1 transition hover:text-white">
            Início
          </a>
          {MENU_KEYS.map((k) => (
            <div key={k} onMouseEnter={() => hoverOpen(k)} onMouseLeave={hoverClose}>
              <button
                aria-expanded={open === k}
                aria-controls={`menu-${k}`}
                onClick={() => toggle(k)}
                className={`flex items-center gap-1.5 rounded-lg px-3 py-1.5 transition hover:text-white ${open === k ? "bg-white/10 text-white" : ""}`}
              >
                {MENUS[k].label} <ChevronDown className={`size-4 transition ${open === k ? "rotate-180" : ""}`} aria-hidden />
              </button>
            </div>
          ))}
          {links.map(([l, h]) => (
            <a key={h} href={h} className="px-1 transition hover:text-white">
              {l}
            </a>
          ))}
        </nav>

        <div className="flex items-center gap-2">
          <a href={WAITER_HREF} className="hidden whitespace-nowrap px-2 py-2 text-sm text-white/60 transition hover:text-white xl:block">
            Sou garçom
          </a>
          <a
            href={LOGIN_HREF}
            className="hidden items-center gap-2 whitespace-nowrap rounded-full px-2 py-2 text-sm font-bold text-white/80 transition hover:text-white lg:flex"
          >
            Entrar <CircleUser className="size-6" aria-hidden />
          </a>
          <a href={ctaHref} className="whitespace-nowrap rounded-full bg-[rgb(var(--gr))] px-5 py-2 text-sm font-bold text-black transition hover:brightness-110">
            Falar com a gente
          </a>
          <button
            className="grid size-10 place-items-center rounded-full border border-white/10 lg:hidden"
            aria-label={mobile ? "Fechar menu" : "Abrir menu"}
            aria-expanded={mobile}
            onClick={() => setMobile((v) => !v)}
          >
            {mobile ? <X className="size-5" /> : <Menu className="size-5" />}
          </button>
        </div>
      </div>

      {/* Painel desktop */}
      <AnimatePresence>
        {open && current && (
          <motion.div
            key={open}
            id={`menu-${open}`}
            initial={{ opacity: 0, y: -8 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -8 }}
            transition={{ duration: 0.18 }}
            onMouseEnter={() => hoverOpen(open)}
            onMouseLeave={hoverClose}
            className="absolute inset-x-3 top-full mt-3 hidden rounded-3xl border border-white/10 bg-[#120D0A]/95 p-8 shadow-2xl backdrop-blur-xl lg:block"
          >
            <div className="grid grid-cols-[0.8fr_1.6fr] gap-10">
              <div>
                <h3 className="text-xs font-bold uppercase tracking-[0.2em] text-white/45">Em destaque</h3>
                <ul className="mt-5 space-y-4">
                  {current.featured.map((f) => (
                    <li key={f.href}>
                      <a
                        href={`${base}${f.href}`}
                        onClick={() => setOpen(null)}
                        className="group flex items-start gap-4 rounded-2xl p-3 transition hover:bg-white/[0.06]"
                      >
                        <span className="mt-0.5 grid size-16 shrink-0 place-items-center rounded-xl bg-gradient-to-br from-[rgb(var(--gr))] to-[#ff2d00] text-black">
                          <FeaturedIcon icon={f.icon} />
                        </span>
                        <span>
                          <span className="inline-block rounded-full bg-[rgb(var(--gr))] px-2.5 py-0.5 text-[10px] font-extrabold uppercase tracking-wider text-black">
                            {f.badge}
                          </span>
                          <span className="mt-1.5 block text-base font-extrabold text-white">{f.title}</span>
                          <span className="block text-sm leading-snug text-white/55">{f.text}</span>
                        </span>
                      </a>
                    </li>
                  ))}
                </ul>
              </div>
              <div>
                <h3 className="text-xs font-bold uppercase tracking-[0.2em] text-white/45">{current.allTitle}</h3>
                <ul className="mt-5 grid grid-cols-2 gap-x-4 gap-y-1">
                  {current.all.map((s) => (
                    <li key={s.label}>
                      {s.href ? (
                        <a
                          href={`${base}${s.href}`}
                          onClick={() => setOpen(null)}
                          className="block rounded-lg px-3 py-2 text-sm font-semibold text-white transition hover:bg-white/[0.06] hover:text-[rgb(var(--gr))]"
                        >
                          {s.label}
                        </a>
                      ) : (
                        <span aria-disabled className="flex items-center justify-between gap-2 rounded-lg px-3 py-2 text-sm text-white/35">
                          {s.label}
                          <span className="shrink-0 whitespace-nowrap rounded-full border border-white/15 px-2 py-0.5 text-[9px] font-bold uppercase tracking-wider">
                            Em breve
                          </span>
                        </span>
                      )}
                    </li>
                  ))}
                </ul>
              </div>
            </div>
          </motion.div>
        )}
      </AnimatePresence>

      {/* Menu mobile */}
      <AnimatePresence>
        {mobile && (
          <motion.div
            initial={{ opacity: 0, y: -8 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -8 }}
            className="mt-3 max-h-[75vh] overflow-y-auto rounded-3xl border border-white/10 bg-[#120D0A]/95 p-5 backdrop-blur-xl lg:hidden"
          >
            <a href={`${base}/`} onClick={goHome} className="block rounded-lg px-3 py-3 text-sm font-semibold text-white/80">
              Início
            </a>
            {MENU_KEYS.map((k) => (
              <MobileMenu key={k} menu={MENUS[k]} base={base} onNavigate={() => setMobile(false)} />
            ))}
            <div className="mt-2 flex flex-col">
              <a href={LOGIN_HREF} className="flex items-center gap-2 rounded-lg px-3 py-3 text-sm font-semibold text-white/80">
                <CircleUser className="size-5" aria-hidden /> Entrar
              </a>
              <a href={WAITER_HREF} className="flex items-center gap-2 rounded-lg px-3 py-3 text-sm font-semibold text-white/80">
                <CircleUser className="size-5" aria-hidden /> Entrar como garçom
              </a>
              {links.map(([l, h]) => (
                <a key={h} href={h} onClick={() => setMobile(false)} className="rounded-lg px-3 py-3 text-sm font-semibold text-white/80">
                  {l}
                </a>
              ))}
            </div>
          </motion.div>
        )}
      </AnimatePresence>
    </header>
  );
}

function MobileMenu({ menu, base, onNavigate }: { menu: MenuDef; base: string; onNavigate: () => void }) {
  const [on, setOn] = useState(false);
  return (
    <div>
      <button
        aria-expanded={on}
        onClick={() => setOn((v) => !v)}
        className="flex w-full items-center justify-between rounded-lg px-3 py-3 text-sm font-semibold text-white/80"
      >
        {menu.label} <ChevronDown className={`size-4 transition ${on ? "rotate-180" : ""}`} aria-hidden />
      </button>
      {on && (
        <ul className="mb-2 ml-2 border-l border-white/10 pl-3">
          {menu.all.map((s) => (
            <li key={s.label}>
              {s.href ? (
                <a href={`${base}${s.href}`} onClick={onNavigate} className="block px-3 py-2.5 text-sm font-semibold text-[rgb(var(--gr))]">
                  {s.label}
                </a>
              ) : (
                <span className="flex items-center justify-between px-3 py-2.5 text-sm text-white/35">
                  {s.label}
                  <span className="shrink-0 whitespace-nowrap rounded-full border border-white/15 px-2 py-0.5 text-[9px] font-bold uppercase">Em breve</span>
                </span>
              )}
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
