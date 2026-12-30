"use client";

import { useState, useSyncExternalStore } from "react";
import { motion, useReducedMotion } from "framer-motion";
import { Mail, MessageCircle, Plus } from "lucide-react";
import type { Qa, SiteContent } from "./content";
import { SiteNav } from "./SiteNav";

/* Identidade: preto frio e papel, cantos retos com corte diagonal, Bebas + Barlow e a ponta da faixa. */
export const DISPLAY = { fontFamily: "var(--font-bebas-neue), Impact, sans-serif" } as const;
export const BODY = { fontFamily: "var(--font-barlow), system-ui, sans-serif" } as const;
export const CUT = "[clip-path:polygon(14px_0,100%_0,100%_calc(100%-14px),calc(100%-14px)_100%,0_100%,0_14px)]";
export const BTN = `inline-flex items-center justify-center gap-3 px-8 py-4 text-sm font-bold uppercase tracking-[0.14em] transition ${CUT}`;
export const BTN_PRIMARY = `${BTN} bg-[rgb(var(--fg))] text-white hover:brightness-125`;

/** "#E11D48" → "225 29 72" para usar em rgb(var(--fg) / alpha). */
function rgb(hex: string) {
  const n = parseInt(hex.slice(1), 16);
  return `${(n >> 16) & 255} ${(n >> 8) & 255} ${n & 255}`;
}

/**
 * No domínio próprio (fightgrowth.fgaos.com.br) o site fica em "/"; direto na página (dev, Vercel) ele fica
 * em "/fightgrowth". Os links precisam respeitar os dois.
 */
const noopSubscribe = () => () => {};
export function useBase() {
  return useSyncExternalStore(
    noopSubscribe,
    () => (window.location.pathname.startsWith("/fightgrowth") ? "/fightgrowth" : ""),
    () => "",
  );
}

/** WhatsApp publicado; sem ele, e-mail; sem nenhum, string vazia. */
export function contactLink(contact: SiteContent["contact"], text: string) {
  if (contact.whatsapp) return `https://wa.me/${contact.whatsapp}?text=${encodeURIComponent(text)}`;
  return contact.email ? `mailto:${contact.email}?body=${encodeURIComponent(text)}` : "";
}

export function Shell({ content, children }: { content: SiteContent; children: React.ReactNode }) {
  const cta = contactLink(content.contact, "Olá! Quero conhecer o FightGrowth.");
  const base = useBase();
  return (
    <main
      style={{ ...BODY, ["--fg" as string]: rgb(content.theme.accent) }}
      className="relative min-h-screen overflow-x-clip bg-[#08090B] text-[#F3F1EE] selection:bg-[rgb(var(--fg))] selection:text-white"
    >
      <SiteNav ctaHref={cta || `${base}/suporte#contato`} />
      {children}
      <section className="relative overflow-hidden bg-[rgb(var(--fg))] px-6 py-24 text-white">
        <Stripes className="absolute -right-10 top-0 h-full w-72 opacity-25" />
        <div className="relative mx-auto flex max-w-6xl flex-wrap items-end justify-between gap-8">
          <h2 className="max-w-3xl text-[clamp(2.8rem,7vw,6rem)] uppercase leading-[0.9]" style={DISPLAY}>
            {content.home.ctaTitle}
          </h2>
          <a href={cta || `${base}/suporte#contato`} className={`${BTN} bg-[#08090B] text-white hover:bg-black`}>
            {content.contact.whatsapp ? <MessageCircle className="size-5" aria-hidden /> : <Mail className="size-5" aria-hidden />}
            Falar com a gente
          </a>
        </div>
      </section>
      <footer className="px-6 py-10 text-center text-xs uppercase tracking-[0.2em] text-white/40">
        © {new Date().getFullYear()} FightGrowth · uma infraestrutura FGA
      </footer>
    </main>
  );
}

/** Listras diagonais, a assinatura visual do FightGrowth. */
export function Stripes({ className = "" }: { className?: string }) {
  return (
    <div
      aria-hidden
      className={`pointer-events-none ${className}`}
      style={{ backgroundImage: "repeating-linear-gradient(115deg, currentColor 0 18px, transparent 18px 40px)" }}
    />
  );
}

/** Ponta de faixa com graus: marca de seção. */
export function Belt({ children, degrees = 4 }: { children: React.ReactNode; degrees?: number }) {
  return (
    <span className="inline-flex items-center gap-3 text-xs font-bold uppercase tracking-[0.22em]">
      <span aria-hidden className="flex h-4 items-stretch gap-[3px] bg-[rgb(var(--fg))] px-1.5">
        {Array.from({ length: degrees }, (_, i) => (
          <span key={i} className="w-[3px] bg-white" />
        ))}
      </span>
      {children}
    </span>
  );
}

export function Reveal({ children, delay = 0, className = "" }: { children: React.ReactNode; delay?: number; className?: string }) {
  const reduce = useReducedMotion();
  return (
    <motion.div
      className={className}
      initial={reduce ? false : { opacity: 0, x: -28 }}
      whileInView={{ opacity: 1, x: 0 }}
      viewport={{ once: true, margin: "-60px" }}
      transition={{ duration: 0.5, delay, ease: "easeOut" }}
    >
      {children}
    </motion.div>
  );
}

export function PageHero({ eyebrow, title, subtitle, children }: { eyebrow: string; title: string; subtitle: string; children?: React.ReactNode }) {
  return (
    <section className="relative overflow-hidden border-b border-white/10 px-6 pb-16 pt-40">
      <Stripes className="absolute -right-24 top-0 h-full w-96 text-[rgb(var(--fg))] opacity-20" />
      <div className="relative mx-auto max-w-6xl">
        <Belt degrees={2}>{eyebrow}</Belt>
        <h1 className="mt-6 max-w-4xl text-[clamp(3.2rem,9vw,7rem)] uppercase leading-[0.88]" style={DISPLAY}>
          {title}
        </h1>
        <p className="mt-5 max-w-xl text-xl leading-relaxed text-white/70">{subtitle}</p>
        {children}
      </div>
    </section>
  );
}

export function Faq({ items }: { items: Qa[] }) {
  const [open, setOpen] = useState<number | null>(0);
  if (!items.length) return null;
  return (
    <section id="faq" className="mx-auto grid max-w-6xl gap-10 px-6 py-24 lg:grid-cols-[0.6fr_1.4fr]">
      <h2 className="text-6xl uppercase leading-[0.9]" style={DISPLAY}>
        Perguntas
        <br />
        <span className="text-[rgb(var(--fg))]">frequentes</span>
      </h2>
      <div className="border-t border-white/15">
        {items.map((f, i) => {
          const on = open === i;
          return (
            <div key={f.q} className="border-b border-white/15">
              <button aria-expanded={on} onClick={() => setOpen(on ? null : i)} className="flex w-full items-center justify-between gap-4 py-6 text-left text-xl font-semibold">
                {f.q}
                <Plus className={`size-5 shrink-0 text-[rgb(var(--fg))] transition ${on ? "rotate-45" : ""}`} aria-hidden />
              </button>
              {on && <p className="pb-6 text-lg leading-relaxed text-white/65">{f.a}</p>}
            </div>
          );
        })}
      </div>
    </section>
  );
}
