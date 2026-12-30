"use client";

import { useState } from "react";
import { Mail, MessageCircle, Plus, Search } from "lucide-react";
import type { SiteContent } from "./content";
import { BTN, BTN_PRIMARY, CUT, DISPLAY, PageHero, Shell, contactLink } from "./ui";

const norm = (t: string) => t.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();

export function SupportPage({ content }: { content: SiteContent }) {
  const { contact, support: s } = content;
  const [query, setQuery] = useState("");
  const wa = contact.whatsapp ? contactLink(contact, "Olá! Preciso de ajuda com o FightGrowth.") : "";
  const mail = contact.email ? `mailto:${contact.email}` : "";
  const q = norm(query.trim());

  // "Pergunta | Resposta": separa só no primeiro "|".
  const topics = s.topics
    .map((t) => ({
      title: t.title,
      articles: t.articles
        .map((line) => {
          const [question, ...rest] = line.split("|");
          return { q: question.trim(), a: rest.join("|").trim() };
        })
        .filter((x) => x.q && x.a && (!q || norm(`${x.q} ${x.a}`).includes(q))),
    }))
    .filter((t) => t.articles.length);

  return (
    <Shell content={content}>
      <PageHero {...s.hero}>
        <form role="search" onSubmit={(e) => e.preventDefault()} className="mt-9 flex max-w-2xl items-center gap-3 border-2 border-white/20 px-5 focus-within:border-[rgb(var(--fg))]">
          <Search className="size-5 shrink-0 text-white/45" aria-hidden />
          <input
            type="search"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder={s.searchPlaceholder}
            aria-label="Buscar no suporte"
            className="min-w-0 flex-1 bg-transparent py-4 text-lg outline-none placeholder:text-white/40"
          />
        </form>
      </PageHero>

      <section className="mx-auto grid max-w-6xl gap-12 px-6 py-20 lg:grid-cols-[1.7fr_1fr]">
        <div aria-live="polite" className="space-y-12">
          {!topics.length && <p className="text-lg text-white/60">Nenhum resultado para essa busca.</p>}
          {topics.map((t) => (
            <div key={t.title}>
              <h2 className="border-b-2 border-[rgb(var(--fg))] pb-2 text-4xl uppercase" style={DISPLAY}>
                {t.title}
              </h2>
              {t.articles.map((a) => (
                <details key={a.q} className="group border-b border-white/15">
                  <summary className="flex cursor-pointer list-none items-center justify-between gap-4 py-5 text-lg font-semibold">
                    {a.q}
                    <Plus className="size-5 shrink-0 text-[rgb(var(--fg))] transition group-open:rotate-45" aria-hidden />
                  </summary>
                  <p className="pb-5 text-lg leading-relaxed text-white/65">{a.a}</p>
                </details>
              ))}
            </div>
          ))}
        </div>

        <aside id="contato" className={`h-fit scroll-mt-28 bg-white/[0.05] p-8 lg:sticky lg:top-28 ${CUT}`}>
          <h2 className="text-4xl uppercase" style={DISPLAY}>
            {s.contact.title}
          </h2>
          <p className="mt-2 text-white/65">{s.contact.text}</p>
          {s.contact.hours && <p className="mt-3 font-bold">Atendimento: {s.contact.hours}</p>}
          <div className="mt-6 flex flex-col gap-3">
            {wa && (
              <a href={wa} className={BTN_PRIMARY}>
                <MessageCircle className="size-4" aria-hidden /> Chamar no WhatsApp
              </a>
            )}
            {mail && (
              <a href={mail} className={`${BTN} bg-white/10 hover:bg-white/20`}>
                <Mail className="size-4" aria-hidden /> Enviar e-mail
              </a>
            )}
            {!wa && !mail && (
              <p role="alert" className="border border-white/15 p-3 text-center text-sm text-white/60">
                Contato ainda não configurado.
              </p>
            )}
          </div>
        </aside>
      </section>
    </Shell>
  );
}
