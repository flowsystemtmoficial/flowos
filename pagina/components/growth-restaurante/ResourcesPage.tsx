"use client";

import { ArrowRight, Check, MessageCircle } from "lucide-react";
import type { SiteContent } from "./content";
import { BODY, DISPLAY, rgb } from "./theme";
import { SiteNav } from "./SiteNav";
import { Eyebrow, Faq, FinalCta, Grain, Reveal } from "./GrowthSite";

export function ResourcesPage({ content }: { content: SiteContent }) {
  const { theme, contact, resources: r } = content;
  const wa = contact.whatsapp ? `https://wa.me/${contact.whatsapp}?text=${encodeURIComponent("Olá! Quero conhecer os recursos da ChefGrowth.")}` : "";
  const cta = wa || (contact.email ? `mailto:${contact.email}` : "");

  return (
    <main
      style={{ ...BODY, ["--gr" as string]: rgb(theme.accent) }}
      className="relative min-h-screen overflow-x-clip bg-[#0A0807] text-[#F5EFE8] selection:bg-[rgb(var(--gr))] selection:text-black"
    >
      <Grain />
      <SiteNav ctaHref={cta || "#recursos"} />

      <section className="relative px-6 pb-12 pt-36 text-center">
        <div aria-hidden className="absolute inset-0 overflow-hidden">
          <div className="absolute left-1/2 top-[-20%] size-[800px] -translate-x-1/2 rounded-full bg-[rgb(var(--gr)/0.25)] blur-[160px]" />
        </div>
        <div className="relative z-10 mx-auto max-w-3xl">
          <Reveal>
            <Eyebrow>{r.hero.eyebrow}</Eyebrow>
          </Reveal>
          <Reveal delay={0.1}>
            <h1 className="mt-6 text-[clamp(2.6rem,6.5vw,5.5rem)] uppercase leading-[0.96]" style={DISPLAY}>
              {r.hero.title}
            </h1>
            <p className="mx-auto mt-6 max-w-xl text-lg leading-relaxed text-white/70">{r.hero.subtitle}</p>
            {cta && (
              <a
                href={cta}
                className="mt-8 inline-flex items-center gap-3 rounded-full bg-[rgb(var(--gr))] px-8 py-4 font-extrabold text-black transition hover:scale-[1.03]"
              >
                {wa && <MessageCircle className="size-5" aria-hidden />}
                {r.hero.ctaLabel}
                <ArrowRight className="size-5" aria-hidden />
              </a>
            )}
          </Reveal>
        </div>
      </section>

      <section id="recursos" className="mx-auto max-w-6xl px-6 pb-24">
        {r.groups.length > 1 && (
          <nav aria-label="Categorias de recursos" className="mb-10 flex flex-wrap justify-center gap-2">
            {r.groups.map((g, i) => (
              <a
                key={g.title}
                href={`#grupo-${i}`}
                className="rounded-full border border-white/15 px-4 py-2 text-sm font-bold text-white/70 transition hover:border-[rgb(var(--gr))] hover:text-white"
              >
                {g.title}
              </a>
            ))}
          </nav>
        )}
        <div className="space-y-5">
          {r.groups.map((g, i) => (
            <Reveal key={g.title} className="scroll-mt-28 rounded-3xl border border-white/10 bg-white/[0.03] p-8 md:p-10">
              <div id={`grupo-${i}`} className="grid gap-8 md:grid-cols-[0.8fr_1.6fr]">
                <div>
                  <span className="text-4xl text-[rgb(var(--gr))]" style={DISPLAY}>
                    {String(i + 1).padStart(2, "0")}
                  </span>
                  <h2 className="mt-2 text-3xl uppercase leading-tight" style={DISPLAY}>
                    {g.title}
                  </h2>
                  {g.text && <p className="mt-3 text-white/65">{g.text}</p>}
                </div>
                <ul className="grid gap-x-6 gap-y-3 sm:grid-cols-2">
                  {g.items.map((it) => (
                    <li key={it} className="flex items-start gap-3 rounded-xl bg-black/30 px-4 py-3 text-sm font-semibold">
                      <Check className="mt-0.5 size-4 shrink-0 text-[rgb(var(--gr))]" aria-hidden />
                      {it}
                    </li>
                  ))}
                </ul>
              </div>
            </Reveal>
          ))}
        </div>
      </section>

      {r.faq.length > 0 && <Faq items={r.faq} />}
      <FinalCta ctaHref={cta || "#recursos"} contact={contact} />
    </main>
  );
}
