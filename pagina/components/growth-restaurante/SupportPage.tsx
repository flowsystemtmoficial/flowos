"use client";

import { useMemo, useState } from "react";
import { ChevronDown, Folder, Mail, MessageCircle, Search } from "lucide-react";
import type { SiteContent } from "./content";
import { BODY, DISPLAY, rgb } from "./theme";
import { SiteNav } from "./SiteNav";
import { Eyebrow, Grain, Reveal } from "./GrowthSite";

type Article = { topic: number; q: string; a: string };

/** "Pergunta | Resposta": separa só no primeiro "|" (a resposta pode ter outros). */
function parseArticle(line: string, topic: number): Article | null {
  const i = line.indexOf("|");
  if (i < 0) return null;
  const q = line.slice(0, i).trim();
  const a = line.slice(i + 1).trim();
  return q && a ? { topic, q, a } : null;
}

const norm = (t: string) => t.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();

export function SupportPage({ content }: { content: SiteContent }) {
  const { theme, contact, support: s } = content;
  const [query, setQuery] = useState("");
  const [topic, setTopic] = useState<number | null>(null);
  const [openKey, setOpenKey] = useState<string | null>(null);

  const wa = contact.whatsapp ? `https://wa.me/${contact.whatsapp}?text=${encodeURIComponent("Olá! Preciso de ajuda com a ChefGrowth.")}` : "";
  const mail = contact.email ? `mailto:${contact.email}` : "";

  const articles = useMemo(() => s.topics.map((t, i) => t.articles.map((l) => parseArticle(l, i)).filter((x): x is Article => !!x)), [s.topics]);
  const q = norm(query.trim());
  const results = useMemo(
    () => (q ? articles.flat().filter((a) => norm(a.q).includes(q) || norm(a.a).includes(q)) : []),
    [articles, q],
  );
  const shown: Article[] = q ? results : topic !== null ? articles[topic] : [];

  return (
    <main
      style={{ ...BODY, ["--gr" as string]: rgb(theme.accent) }}
      className="relative min-h-screen overflow-x-clip bg-[#0A0807] text-[#F5EFE8] selection:bg-[rgb(var(--gr))] selection:text-black"
    >
      <Grain />
      <SiteNav ctaHref={wa || mail || "#contato"} />

      <section className="relative px-6 pb-10 pt-36 text-center">
        <div aria-hidden className="absolute inset-0 overflow-hidden">
          <div className="absolute left-1/2 top-[-25%] size-[800px] -translate-x-1/2 rounded-full bg-[rgb(var(--gr)/0.22)] blur-[160px]" />
        </div>
        <div className="relative z-10 mx-auto max-w-3xl">
          <Reveal>
            <Eyebrow>{s.hero.eyebrow}</Eyebrow>
          </Reveal>
          <Reveal delay={0.1}>
            <h1 className="mt-6 text-[clamp(2.6rem,6.5vw,5rem)] uppercase leading-[0.96]" style={DISPLAY}>
              {s.hero.title}
            </h1>
            <p className="mx-auto mt-5 max-w-xl text-lg text-white/70">{s.hero.subtitle}</p>
          </Reveal>
          <form role="search" onSubmit={(e) => e.preventDefault()} className="mx-auto mt-9 flex max-w-2xl items-center gap-3 rounded-full border border-white/15 bg-white/[0.05] py-2 pl-6 pr-2 focus-within:border-[rgb(var(--gr))]">
            <Search className="size-5 shrink-0 text-white/45" aria-hidden />
            <input
              type="search"
              value={query}
              onChange={(e) => {
                setQuery(e.target.value);
                setOpenKey(null);
              }}
              placeholder={s.searchPlaceholder}
              aria-label="Buscar no suporte"
              className="min-w-0 flex-1 bg-transparent py-3 text-base outline-none placeholder:text-white/40"
            />
            {query && (
              <button type="button" onClick={() => setQuery("")} className="rounded-full bg-white/10 px-4 py-2.5 text-sm font-bold hover:bg-white/20">
                Limpar
              </button>
            )}
          </form>
        </div>
      </section>

      <section className="mx-auto grid max-w-6xl gap-10 px-6 pb-24 lg:grid-cols-[1.7fr_1fr]">
        <div>
          <h2 className="text-3xl uppercase" style={DISPLAY}>
            {q ? "Resultados da busca" : "Escolha um assunto"}
          </h2>
          <p aria-live="polite" className="mt-1 min-h-5 text-sm text-white/55">
            {q ? (results.length ? `${results.length} ${results.length === 1 ? "resultado" : "resultados"}` : "Nenhum resultado para essa busca.") : ""}
          </p>

          {!q && (
            <ul className="mt-4 grid gap-3 sm:grid-cols-2">
              {s.topics.map((t, i) => (
                <li key={t.title}>
                  <button
                    onClick={() => {
                      setTopic(topic === i ? null : i);
                      setOpenKey(null);
                    }}
                    aria-pressed={topic === i}
                    className={`flex w-full items-center gap-4 rounded-2xl border p-4 text-left transition ${
                      topic === i ? "border-[rgb(var(--gr))] bg-[rgb(var(--gr)/0.1)]" : "border-white/10 bg-white/[0.03] hover:bg-white/[0.06]"
                    }`}
                  >
                    <Folder className="size-6 shrink-0 text-[rgb(var(--gr))]" aria-hidden />
                    <span className="flex-1">
                      <span className="block font-extrabold">
                        {String(i + 1).padStart(2, "0")} · {t.title}
                      </span>
                      <span className="block text-xs text-white/50">{articles[i].length} perguntas</span>
                    </span>
                  </button>
                </li>
              ))}
            </ul>
          )}

          {shown.length > 0 && (
            <div className="mt-6 divide-y divide-white/10 rounded-3xl border border-white/10 bg-white/[0.03]">
              {q === "" && topic !== null && <p className="px-6 pt-5 text-xs font-bold uppercase tracking-wider text-white/45">{s.topics[topic].title}</p>}
              {shown.map((a) => {
                const key = `${a.topic}-${a.q}`;
                const on = openKey === key;
                return (
                  <div key={key}>
                    <button
                      aria-expanded={on}
                      onClick={() => setOpenKey(on ? null : key)}
                      className="flex w-full items-center justify-between gap-4 px-6 py-4 text-left font-bold"
                    >
                      <span>
                        {q && <span className="mb-0.5 block text-[10px] uppercase tracking-wider text-[rgb(var(--gr))]">{s.topics[a.topic].title}</span>}
                        {a.q}
                      </span>
                      <ChevronDown className={`size-5 shrink-0 transition ${on ? "rotate-180" : ""}`} aria-hidden />
                    </button>
                    {on && <p className="px-6 pb-5 leading-relaxed text-white/70">{a.a}</p>}
                  </div>
                );
              })}
            </div>
          )}

          {q && results.length === 0 && (wa || mail) && (
            <a href={wa || mail} className="mt-5 inline-flex items-center gap-2 rounded-full border border-white/25 px-6 py-3 text-sm font-bold hover:border-[rgb(var(--gr))]">
              Falar com o suporte
            </a>
          )}
        </div>

        <aside id="contato" className="h-fit rounded-3xl border border-white/10 bg-white/[0.03] p-7 lg:sticky lg:top-28">
          <h2 className="text-2xl uppercase" style={DISPLAY}>
            {s.contact.title}
          </h2>
          <p className="mt-2 text-sm text-white/65">{s.contact.text}</p>
          {s.contact.hours && <p className="mt-3 text-sm font-bold text-white/80">Atendimento: {s.contact.hours}</p>}
          <div className="mt-5 flex flex-col gap-3">
            {wa && (
              <a href={wa} className="flex items-center justify-center gap-2 rounded-full bg-[rgb(var(--gr))] px-6 py-3.5 text-sm font-extrabold text-black transition hover:scale-[1.02]">
                <MessageCircle className="size-4" aria-hidden /> Chamar no WhatsApp
              </a>
            )}
            {mail && (
              <a href={mail} className="flex items-center justify-center gap-2 rounded-full border border-white/25 px-6 py-3.5 text-sm font-bold hover:border-[rgb(var(--gr))]">
                <Mail className="size-4" aria-hidden /> Enviar e-mail
              </a>
            )}
            {!wa && !mail && <p role="alert" className="rounded-2xl border border-white/15 p-3 text-center text-xs text-white/60">Contato ainda não configurado.</p>}
          </div>
        </aside>
      </section>

      <footer className="px-6 pb-10 text-center text-xs text-white/40">© {new Date().getFullYear()} ChefGrowth · uma infraestrutura FGA</footer>
    </main>
  );
}
