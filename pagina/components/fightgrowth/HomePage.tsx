"use client";

import { useEffect, useState } from "react";
import { useReducedMotion } from "framer-motion";
import { ArrowRight, Check, Sparkles, X } from "lucide-react";
import type { SiteContent } from "./content";
import { BTN, BTN_PRIMARY, Belt, CUT, DISPLAY, Faq, Reveal, Shell, Stripes, contactLink, useBase } from "./ui";

export function HomePage({ content }: { content: SiteContent }) {
  const { hero, home, layers, faq, contact, pricing } = content;
  const base = useBase();
  const cta = contactLink(contact, "Quero conhecer a infraestrutura FightGrowth") || "#camadas";
  const words = hero.title.split(". ");

  return (
    <Shell content={content}>
      <section className="relative overflow-hidden px-6 pb-20 pt-36">
        <Stripes className="absolute -left-32 bottom-0 h-72 w-[36rem] text-[rgb(var(--fg))] opacity-15" />
        <div aria-hidden className="absolute -right-40 -top-40 size-[640px] rounded-full border-[70px] border-[rgb(var(--fg)/0.12)]" />
        <div className="relative mx-auto grid max-w-6xl items-center gap-14 lg:grid-cols-[1.2fr_0.8fr]">
          <div>
            <Belt>{hero.eyebrow}</Belt>
            <h1 className="mt-7 text-[clamp(3.6rem,9vw,7.6rem)] uppercase leading-[0.86]" style={DISPLAY}>
              {words.map((w, i) => (
                <span key={i} className={`block ${i === words.length - 1 && i > 0 ? "text-[rgb(var(--fg))]" : ""}`}>
                  {w}
                  {i < words.length - 1 ? "." : ""}
                </span>
              ))}
            </h1>
            <p className="mt-7 max-w-xl text-xl leading-relaxed text-white/70">{hero.subtitle}</p>
            <div className="mt-9 flex flex-wrap gap-3">
              <a href={cta} className={BTN_PRIMARY}>
                {hero.ctaLabel} <ArrowRight className="size-5" aria-hidden />
              </a>
              <a href={`${base}/planos`} className={`${BTN} bg-white/10 text-white hover:bg-white/20`}>
                Ver planos
              </a>
            </div>
            {home.heroNote && <p className="mt-5 text-sm uppercase tracking-[0.14em] text-white/45">{home.heroNote}</p>}
          </div>
          <RoundClock />
        </div>
      </section>

      {home.facts.length > 0 && (
        <ul aria-label="Resumo" className="grid border-y border-white/10 sm:grid-cols-2 lg:grid-cols-4">
          {home.facts.map((f, i) => (
            <li key={f} className="flex items-center gap-4 border-white/10 px-6 py-6 text-lg font-semibold uppercase lg:border-r lg:last:border-r-0">
              <span className="text-3xl text-[rgb(var(--fg))]" style={DISPLAY}>
                {String(i + 1).padStart(2, "0")}
              </span>
              {f}
            </li>
          ))}
        </ul>
      )}

      <section className="bg-[#F3F1EE] px-6 py-24 text-[#08090B]">
        <div className="mx-auto max-w-6xl">
          <h2 className="max-w-3xl text-[clamp(2.8rem,6vw,5rem)] uppercase leading-[0.9]" style={DISPLAY}>
            {home.whyTitle}
          </h2>
          <div className="mt-12 border-t-4 border-[#08090B]">
            {home.why.map((w, i) => (
              <Reveal key={w.title} delay={i * 0.07} className="grid gap-3 border-b border-black/15 py-8 md:grid-cols-[120px_1fr_1.4fr] md:items-center">
                <span className="text-5xl text-[rgb(var(--fg))]" style={DISPLAY}>
                  R{i + 1}
                </span>
                <h3 className="text-4xl uppercase leading-none" style={DISPLAY}>
                  {w.title}
                </h3>
                <p className="text-lg text-black/65">{w.text}</p>
              </Reveal>
            ))}
          </div>
        </div>
      </section>

      <section className="mx-auto max-w-6xl px-6 py-24">
        <h2 className="text-[clamp(2.8rem,6vw,5rem)] uppercase leading-[0.9]" style={DISPLAY}>
          {home.solutionsTitle}
        </h2>
        <div className="mt-12 grid gap-4 sm:grid-cols-2">
          {home.solutions.map((s, i) => (
            <Reveal key={s.title} delay={i * 0.06}>
              <a href={`${base}${s.href}`} className={`group relative flex h-full min-h-56 flex-col justify-end overflow-hidden bg-white/[0.05] p-8 transition hover:bg-[rgb(var(--fg))] ${CUT}`}>
                <span aria-hidden className="absolute right-6 top-2 text-[7rem] leading-none text-white/10" style={DISPLAY}>
                  {String(i + 1).padStart(2, "0")}
                </span>
                <h3 className="text-4xl uppercase leading-none" style={DISPLAY}>
                  {s.title}
                </h3>
                <p className="mt-3 text-lg text-white/75">{s.text}</p>
                <span className="mt-5 inline-flex items-center gap-2 text-sm font-bold uppercase tracking-[0.14em]">
                  Ver recursos <ArrowRight className="size-4 transition group-hover:translate-x-1" aria-hidden />
                </span>
              </a>
            </Reveal>
          ))}
        </div>
      </section>

      <section className="relative overflow-hidden border-y border-white/10 px-6 py-24">
        <div className="mx-auto grid max-w-6xl gap-12 lg:grid-cols-2 lg:items-center">
          <div>
            <Belt degrees={3}>Inteligência artificial</Belt>
            <h2 className="mt-6 text-[clamp(2.8rem,6vw,5rem)] uppercase leading-[0.9]" style={DISPLAY}>
              {home.aiTitle}
            </h2>
            <p className="mt-5 text-xl leading-relaxed text-white/70">{home.aiText}</p>
          </div>
          <ul className="space-y-3">
            {home.aiItems.map((a, i) => (
              <Reveal key={a} delay={i * 0.07}>
                <li className="flex items-start gap-4 border-l-4 border-[rgb(var(--fg))] bg-white/[0.04] p-6 text-lg font-medium">
                  <Sparkles className="mt-0.5 size-5 shrink-0 text-[rgb(var(--fg))]" aria-hidden />
                  {a}
                </li>
              </Reveal>
            ))}
          </ul>
        </div>
      </section>

      <Layers layers={layers} />

      <section className="bg-[#F3F1EE] px-6 py-24 text-[#08090B]">
        <div className="mx-auto max-w-6xl">
          <h2 className="text-[clamp(2.8rem,6vw,5rem)] uppercase leading-[0.9]" style={DISPLAY}>
            {home.compareTitle}
          </h2>
          <div className="mt-12 grid md:grid-cols-2">
            <div className="border-2 border-[#08090B] p-8">
              <h3 className="text-3xl uppercase text-black/50" style={DISPLAY}>
                {pricing.compare.withoutTitle}
              </h3>
              <ul className="mt-6 space-y-4">
                {pricing.compare.without.map((x) => (
                  <li key={x} className="flex items-start gap-3 text-lg text-black/55">
                    <X className="mt-1 size-5 shrink-0" aria-hidden />
                    {x}
                  </li>
                ))}
              </ul>
            </div>
            <div className="bg-[#08090B] p-8 text-white">
              <h3 className="text-3xl uppercase text-[rgb(var(--fg))]" style={DISPLAY}>
                {pricing.compare.withTitle}
              </h3>
              <ul className="mt-6 space-y-4">
                {pricing.compare.with.map((x) => (
                  <li key={x} className="flex items-start gap-3 text-lg font-semibold">
                    <Check className="mt-1 size-5 shrink-0 text-[rgb(var(--fg))]" aria-hidden />
                    {x}
                  </li>
                ))}
              </ul>
            </div>
          </div>
        </div>
      </section>

      <Faq items={faq} />
    </Shell>
  );
}

const ROUND = 5 * 60;

/** Ilustração de um cronômetro de luta: só visual, sem dados de ninguém. */
function RoundClock() {
  const reduce = useReducedMotion();
  const [left, setLeft] = useState(ROUND);
  useEffect(() => {
    if (reduce) return;
    const t = setInterval(() => setLeft((v) => (v > 0 ? v - 1 : ROUND)), 1000);
    return () => clearInterval(t);
  }, [reduce]);

  return (
    <div className={`bg-white/[0.05] p-6 ${CUT}`}>
      <div className="flex justify-between text-xs font-bold uppercase tracking-[0.22em] text-white/45">
        <span>Tatame 1</span>
        <span>demonstração</span>
      </div>
      <div className="py-6 text-center text-[clamp(5rem,12vw,8rem)] tabular-nums leading-none" style={DISPLAY}>
        {Math.floor(left / 60)}:{String(left % 60).padStart(2, "0")}
      </div>
      <div className="h-2 bg-white/10">
        <div className="h-full bg-[rgb(var(--fg))] transition-[width] duration-1000 ease-linear" style={{ width: `${(left / ROUND) * 100}%` }} />
      </div>
      <div className="mt-6 grid grid-cols-2 text-center">
        <div className="bg-[#F3F1EE] py-4 text-[#08090B]">
          <span className="block text-xs font-bold uppercase tracking-[0.2em]">Atleta A</span>
          <span className="text-6xl" style={DISPLAY}>4</span>
        </div>
        <div className="bg-[rgb(var(--fg))] py-4">
          <span className="block text-xs font-bold uppercase tracking-[0.2em]">Atleta B</span>
          <span className="text-6xl" style={DISPLAY}>2</span>
        </div>
      </div>
      <p className="mt-4 text-center text-sm text-white/55">Placar de luta na TV, direto do navegador.</p>
    </div>
  );
}

/** As camadas da infraestrutura como graus de uma faixa: clique para abrir cada uma. */
function Layers({ layers }: { layers: SiteContent["layers"] }) {
  const [active, setActive] = useState(0);
  const cur = layers[active] ?? layers[0];
  return (
    <section id="camadas" className="mx-auto max-w-6xl scroll-mt-24 px-6 py-24">
      <h2 className="text-[clamp(2.8rem,6vw,5rem)] uppercase leading-[0.9]" style={DISPLAY}>
        {layers.length} camadas. <span className="text-[rgb(var(--fg))]">Uma academia.</span>
      </h2>
      <div className="mt-10 flex flex-col gap-1 bg-black sm:flex-row">
        {layers.map((l, i) => (
          <button
            key={l.id || l.title}
            aria-pressed={i === active}
            onClick={() => setActive(i)}
            className={`flex-1 px-4 py-6 text-left text-2xl uppercase transition ${i === active ? "bg-[rgb(var(--fg))]" : "bg-white/[0.07] hover:bg-white/15"}`}
            style={DISPLAY}
          >
            <span className="block text-sm text-white/50">{String(i + 1).padStart(2, "0")}</span>
            {l.title}
          </button>
        ))}
      </div>
      <p aria-live="polite" className="mt-6 max-w-2xl text-2xl leading-relaxed text-white/75">
        {cur.text}
      </p>
    </section>
  );
}
