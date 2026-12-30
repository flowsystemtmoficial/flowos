"use client";

import { useState } from "react";
import { Check, MessageCircle } from "lucide-react";
import type { SiteContent } from "./content";
import { BTN_PRIMARY, CUT, DISPLAY, Faq, PageHero, Reveal, Shell, contactLink } from "./ui";

export function PricingPage({ content }: { content: SiteContent }) {
  const { contact, pricing: p } = content;

  return (
    <Shell content={content}>
      <PageHero {...p.hero} />

      <section className="px-6 py-20">
        <div className={`mx-auto grid max-w-6xl gap-5 ${p.plans.length > 1 ? "lg:grid-cols-3" : ""}`}>
          {p.plans.map((pl) => {
            const href = contactLink(contact, `Olá! Quero uma proposta do ${pl.name}.`);
            const single = p.plans.length === 1;
            return (
              <div key={pl.name} className={`grid gap-10 bg-[#F3F1EE] p-8 text-[#08090B] md:p-12 ${single ? "lg:grid-cols-2" : "content-start"} ${CUT}`}>
                <div>
                  <h2 className="text-5xl uppercase leading-none" style={DISPLAY}>
                    {pl.name}
                  </h2>
                  <p className="mt-2 text-lg text-black/60">{pl.tagline}</p>
                  <p className="mt-8 text-7xl uppercase leading-none text-[rgb(var(--fg))]" style={DISPLAY}>
                    {pl.price}
                    {pl.period && <span className="text-2xl text-black/50">{pl.period}</span>}
                  </p>
                  {href ? (
                    <a href={href} className={`${BTN_PRIMARY} mt-8`}>
                      <MessageCircle className="size-4" aria-hidden />
                      {pl.ctaLabel}
                    </a>
                  ) : (
                    <p role="alert" className="mt-8 border border-black/20 p-3 text-sm text-black/60">
                      Contato ainda não configurado.
                    </p>
                  )}
                  {pl.note && <p className="mt-4 text-sm text-black/50">{pl.note}</p>}
                </div>
                <div>
                  <p className="text-xs font-bold uppercase tracking-[0.2em] text-black/50">{pl.lead}</p>
                  <ul className="mt-3 border-t-2 border-[#08090B]">
                    {pl.features.map((f) => (
                      <li key={f} className="flex items-start gap-3 border-b border-black/10 py-4 text-lg font-semibold">
                        <Check className="mt-1 size-5 shrink-0 text-[rgb(var(--fg))]" aria-hidden />
                        {f}
                      </li>
                    ))}
                  </ul>
                </div>
              </div>
            );
          })}
        </div>
      </section>

      <Builder builder={p.builder} contact={contact} />

      {p.steps.length > 0 && (
        <section className="border-t border-white/10 px-6 py-24">
          <div className="mx-auto max-w-6xl">
            <h2 className="text-6xl uppercase" style={DISPLAY}>
              Como começar
            </h2>
            <ol className="mt-10 grid gap-8 md:grid-cols-3">
              {p.steps.map((s, i) => (
                <Reveal key={s.title} delay={i * 0.08}>
                  <li className="border-t-4 border-[rgb(var(--fg))] pt-5">
                    <span className="text-2xl text-white/40" style={DISPLAY}>
                      ROUND {i + 1}
                    </span>
                    <h3 className="text-4xl uppercase" style={DISPLAY}>
                      {s.title}
                    </h3>
                    <p className="mt-2 text-lg text-white/65">{s.text}</p>
                  </li>
                </Reveal>
              ))}
            </ol>
          </div>
        </section>
      )}

      <Faq items={p.faq} />
    </Shell>
  );
}

/** Marque o que precisa e envie: não há preço por módulo, a proposta é sob consulta. */
function Builder({ builder, contact }: { builder: SiteContent["pricing"]["builder"]; contact: SiteContent["contact"] }) {
  const [picked, setPicked] = useState<Set<string>>(new Set());
  const chosen = builder.modules.filter((m) => picked.has(m.title));
  const href = contactLink(contact, `Olá! Quero uma proposta do FightGrowth com:\n${chosen.map((m) => `- ${m.title}`).join("\n")}`);
  if (!builder.modules.length) return null;

  const toggle = (title: string) =>
    setPicked((cur) => {
      const n = new Set(cur);
      if (!n.delete(title)) n.add(title);
      return n;
    });

  return (
    <section id="montar" className="px-6 pb-24">
      <div className="mx-auto max-w-6xl">
        <h2 className="text-6xl uppercase" style={DISPLAY}>
          {builder.title}
        </h2>
        <p className="mt-2 text-lg text-white/65">{builder.text}</p>
        <ul className="mt-8 grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
          {builder.modules.map((m) => (
            <li key={m.title}>
              <label
                className={`flex h-full cursor-pointer items-start gap-4 border-2 p-5 transition ${
                  picked.has(m.title) ? "border-[rgb(var(--fg))] bg-[rgb(var(--fg)/0.14)]" : "border-white/10 hover:border-white/30"
                }`}
              >
                <input type="checkbox" checked={picked.has(m.title)} onChange={() => toggle(m.title)} className="mt-1.5 size-4 accent-[rgb(var(--fg))]" />
                <span>
                  <span className="block text-lg font-bold">{m.title}</span>
                  <span className="block text-white/55">{m.text}</span>
                </span>
              </label>
            </li>
          ))}
        </ul>
        <div className="mt-8">
          {!href ? (
            <p role="alert" className="text-white/60">
              Contato ainda não configurado.
            </p>
          ) : chosen.length ? (
            <a href={href} className={BTN_PRIMARY}>
              <MessageCircle className="size-4" aria-hidden />
              {builder.sendLabel}
            </a>
          ) : (
            <button disabled className="bg-white/10 px-8 py-4 text-sm font-bold uppercase tracking-[0.14em] text-white/40">
              Marque ao menos um item
            </button>
          )}
        </div>
      </div>
    </section>
  );
}
