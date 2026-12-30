"use client";

import { ArrowRight } from "lucide-react";
import type { SiteContent } from "./content";
import { BTN_PRIMARY, DISPLAY, Faq, PageHero, Reveal, Shell, contactLink } from "./ui";

/** "Aluno e comunidade" → "aluno-e-comunidade": âncora usada pelos cards da home. */
const slug = (t: string) => t.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().replace(/[^a-z0-9]+/g, "-");

export function ResourcesPage({ content }: { content: SiteContent }) {
  const { contact, resources: r } = content;
  const cta = contactLink(contact, "Olá! Quero conhecer os recursos do FightGrowth.");

  return (
    <Shell content={content}>
      <PageHero {...r.hero}>
        {cta && (
          <a href={cta} className={`${BTN_PRIMARY} mt-8`}>
            {r.hero.ctaLabel} <ArrowRight className="size-5" aria-hidden />
          </a>
        )}
      </PageHero>

      {r.groups.map((g, i) => {
        const light = i % 2 === 1;
        return (
          <section key={g.title} id={slug(g.title)} className={`scroll-mt-20 px-6 py-20 ${light ? "bg-[#F3F1EE] text-[#08090B]" : ""}`}>
            <div className="mx-auto grid max-w-6xl gap-10 lg:grid-cols-[0.8fr_1.4fr]">
              <Reveal>
                <span className="text-2xl text-[rgb(var(--fg))]" style={DISPLAY}>
                  ROUND {i + 1}
                </span>
                <h2 className="mt-1 text-6xl uppercase leading-[0.9]" style={DISPLAY}>
                  {g.title}
                </h2>
                {g.text && <p className={`mt-4 text-xl ${light ? "text-black/60" : "text-white/65"}`}>{g.text}</p>}
              </Reveal>
              <ul className={`grid border-t-2 sm:grid-cols-2 sm:gap-x-8 ${light ? "border-[#08090B]" : "border-white/40"}`}>
                {g.items.map((it) => (
                  <li key={it} className={`flex items-center gap-3 border-b py-5 text-lg font-semibold ${light ? "border-black/10" : "border-white/10"}`}>
                    <span aria-hidden className="h-4 w-1.5 shrink-0 -skew-x-12 bg-[rgb(var(--fg))]" />
                    {it}
                  </li>
                ))}
              </ul>
            </div>
          </section>
        );
      })}

      <Faq items={r.faq} />
    </Shell>
  );
}
