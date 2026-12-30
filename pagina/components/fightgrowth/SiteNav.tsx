"use client";

import { useState } from "react";
import { Menu, X } from "lucide-react";
import { BTN_PRIMARY, DISPLAY, useBase } from "./ui";

/** Login do app FitFlow, que mora em /app no domínio do FightGrowth. */
const LOGIN_HREF = "/app#/login";

export function SiteNav({ ctaHref }: { ctaHref: string }) {
  const base = useBase();
  const [open, setOpen] = useState(false);
  const links = [
    ["Início", `${base}/`],
    ["Recursos", `${base}/recursos`],
    ["Planos", `${base}/planos`],
    ["Suporte", `${base}/suporte`],
  ];

  return (
    <header className="fixed inset-x-0 top-0 z-40 border-b border-white/10 bg-[#08090B]/90 backdrop-blur">
      <div className="mx-auto flex h-20 max-w-6xl items-center justify-between gap-4 px-6">
        <a href={`${base}/`} className="flex items-center gap-3 text-3xl tracking-wider" style={DISPLAY}>
          <span aria-hidden className="h-7 w-3 -skew-x-12 bg-[rgb(var(--fg))]" />
          FIGHTGROWTH
        </a>
        <nav aria-label="Principal" className="hidden items-center gap-8 text-sm font-semibold uppercase tracking-[0.14em] text-white/65 lg:flex">
          {links.map(([l, h]) => (
            <a key={l} href={h} className="transition hover:text-white">
              {l}
            </a>
          ))}
        </nav>
        <div className="flex items-center gap-3">
          <a href={LOGIN_HREF} className="hidden text-sm font-bold uppercase tracking-[0.14em] text-white/80 hover:text-white sm:block">
            Entrar
          </a>
          <a href={ctaHref} className={`${BTN_PRIMARY} hidden !px-5 !py-3 sm:inline-flex`}>
            Falar com a gente
          </a>
          <button
            className="grid size-11 place-items-center border border-white/15 lg:hidden"
            aria-label={open ? "Fechar menu" : "Abrir menu"}
            aria-expanded={open}
            onClick={() => setOpen((v) => !v)}
          >
            {open ? <X className="size-5" /> : <Menu className="size-5" />}
          </button>
        </div>
      </div>
      {open && (
        <nav aria-label="Menu" className="flex flex-col border-t border-white/10 px-6 py-4 text-sm font-semibold uppercase tracking-[0.14em] lg:hidden">
          {[...links, ["Entrar", LOGIN_HREF], ["Falar com a gente", ctaHref]].map(([l, h]) => (
            <a key={l} href={h} onClick={() => setOpen(false)} className="border-b border-white/5 py-3 text-white/80">
              {l}
            </a>
          ))}
        </nav>
      )}
    </header>
  );
}
