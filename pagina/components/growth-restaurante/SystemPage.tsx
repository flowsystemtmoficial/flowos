"use client";

import { useState } from "react";
import { motion, useReducedMotion } from "framer-motion";
import { ArrowRight, Check, Flame, Link2, ShieldAlert } from "lucide-react";
import type { SiteContent, SystemPageContent } from "./content";
import { BODY, DISPLAY, rgb } from "./theme";
import { SiteNav } from "./SiteNav";
import { Counter, Eyebrow, Faq, FinalCta, Grain, Reveal } from "./GrowthSite";

export type MockupKind = "salao" | "pedido" | "faturamento" | "garcom" | "gestao" | "caixa";

export type PageProps = {
  content: SiteContent;
  system: SystemPageContent;
  /** Frase da mensagem do WhatsApp: "Quero ver <topic> em ação." */
  topic: string;
  businessOptions: string[];
  /** Mockup de cada funcionalidade, em ordem (repete se houver mais funcionalidades). */
  mockups: MockupKind[];
};

export function SystemPage({ content, system, topic, businessOptions, mockups }: PageProps) {
  const { theme, contact } = content;
  const wa = contact.whatsapp ? `https://wa.me/${contact.whatsapp}` : "";
  const cta = wa || (contact.email ? `mailto:${contact.email}` : "#demonstracao");

  return (
    <main
      style={{ ...BODY, ["--gr" as string]: rgb(theme.accent) }}
      className="relative min-h-screen overflow-x-clip bg-[#0A0807] text-[#F5EFE8] selection:bg-[rgb(var(--gr))] selection:text-black"
    >
      <Grain />
      <SiteNav ctaHref={cta} />
      <Hero system={system} contact={contact} topic={topic} businessOptions={businessOptions} />
      {system.problems.length > 0 && <Problems system={system} />}
      {system.features.map((f, i) => (
        <Feature key={i} index={i} feature={f} mockup={mockups[i % mockups.length]} />
      ))}
      <Integrations system={system} />
      {system.stats.length > 0 && <Stats stats={system.stats} />}
      {system.testimonials.length > 0 && <Voices items={system.testimonials} />}
      {system.seo.paragraphs.length > 0 && <SeoText system={system} />}
      {system.faq.length > 0 && <Faq items={system.faq} />}
      <FinalCta ctaHref={cta} contact={contact} />
    </main>
  );
}

/* ─────────── Hero + formulário ─────────── */

function Hero({
  system,
  contact,
  topic,
  businessOptions,
}: {
  system: SystemPageContent;
  contact: SiteContent["contact"];
  topic: string;
  businessOptions: string[];
}) {
  const { hero } = system;
  return (
    <section className="relative px-6 pb-20 pt-36">
      <div aria-hidden className="absolute inset-0 overflow-hidden">
        <div className="absolute left-[20%] top-[-15%] size-[800px] rounded-full bg-[rgb(var(--gr)/0.25)] blur-[160px]" />
        <div className="absolute bottom-[-25%] right-[-10%] size-[560px] rounded-full bg-[#ff2d00]/15 blur-[140px]" />
      </div>
      <div className="relative z-10 mx-auto grid max-w-6xl items-center gap-12 lg:grid-cols-[1.1fr_0.9fr]">
        <div>
          <Reveal>
            <Eyebrow>{hero.eyebrow}</Eyebrow>
          </Reveal>
          <Reveal delay={0.1}>
            <h1 className="mt-6 text-[clamp(2.6rem,6.5vw,5.5rem)] uppercase leading-[0.96]" style={DISPLAY}>
              {hero.title}
            </h1>
            <p className="mt-6 max-w-xl text-lg leading-relaxed text-white/70">{hero.subtitle}</p>
          </Reveal>
        </div>
        <Reveal delay={0.2}>
          <DemoForm ctaLabel={hero.ctaLabel} contact={contact} topic={topic} options={businessOptions} />
        </Reveal>
      </div>
    </section>
  );
}

function DemoForm({
  ctaLabel,
  contact,
  topic,
  options,
}: {
  ctaLabel: string;
  contact: SiteContent["contact"];
  topic: string;
  options: string[];
}) {
  const [state, setState] = useState({ name: "", email: "", phone: "", business: options[0] });
  const [error, setError] = useState("");
  const set = (k: keyof typeof state) => (e: React.ChangeEvent<HTMLInputElement | HTMLSelectElement>) =>
    setState((s) => ({ ...s, [k]: e.target.value }));

  function submit(e: React.FormEvent) {
    e.preventDefault();
    const phoneDigits = state.phone.replace(/\D/g, "");
    if (state.name.trim().length < 2) return setError("Informe seu nome.");
    if (phoneDigits.length < 10) return setError("Informe um WhatsApp com DDD.");
    if (state.email && !/^\S+@\S+\.\S+$/.test(state.email)) return setError("E-mail inválido.");
    if (!contact.whatsapp && !contact.email) return setError("Contato da ChefGrowth ainda não configurado. Tente novamente em instantes.");
    setError("");
    const text = [
      `Olá! Quero ver ${topic} em ação.`,
      `Nome: ${state.name.trim()}`,
      `Negócio: ${state.business}`,
      `WhatsApp: ${state.phone.trim()}`,
      state.email ? `E-mail: ${state.email.trim()}` : "",
    ]
      .filter(Boolean)
      .join("\n");
    const url = contact.whatsapp
      ? `https://wa.me/${contact.whatsapp}?text=${encodeURIComponent(text)}`
      : `mailto:${contact.email}?subject=${encodeURIComponent("Demonstração ChefGrowth")}&body=${encodeURIComponent(text)}`;
    window.open(url, "_blank", "noopener");
  }

  const field =
    "mt-1.5 w-full rounded-xl border border-white/15 bg-black/40 px-4 py-3 text-sm text-white placeholder:text-white/35 outline-none transition focus:border-[rgb(var(--gr))] focus:ring-2 focus:ring-[rgb(var(--gr)/0.35)]";

  return (
    <form
      id="demonstracao"
      onSubmit={submit}
      noValidate
      className="rounded-[28px] border border-white/10 bg-white/[0.05] p-7 shadow-2xl backdrop-blur-xl"
    >
      <h2 className="text-3xl uppercase" style={DISPLAY}>
        Veja a ChefGrowth em ação
      </h2>
      <p className="mt-1 text-sm text-white/55">Conversamos pelo WhatsApp e mostramos na prática.</p>
      <div className="mt-5 space-y-4">
        <label className="block text-xs font-bold uppercase tracking-wider text-white/60">
          Seu nome
          <input className={field} value={state.name} onChange={set("name")} autoComplete="name" placeholder="Como podemos te chamar?" />
        </label>
        <label className="block text-xs font-bold uppercase tracking-wider text-white/60">
          E-mail <span className="font-medium normal-case text-white/35">(opcional)</span>
          <input className={field} type="email" value={state.email} onChange={set("email")} autoComplete="email" placeholder="voce@suachurrascaria.com" />
        </label>
        <label className="block text-xs font-bold uppercase tracking-wider text-white/60">
          WhatsApp
          <input className={field} type="tel" inputMode="tel" value={state.phone} onChange={set("phone")} autoComplete="tel" placeholder="(85) 99999-9999" />
        </label>
        <label className="block text-xs font-bold uppercase tracking-wider text-white/60">
          Seu negócio
          <select className={field} value={state.business} onChange={set("business")}>
            {options.map((b) => (
              <option key={b} className="bg-[#120D0A]">
                {b}
              </option>
            ))}
          </select>
        </label>
      </div>
      {error && (
        <p role="alert" className="mt-4 flex items-center gap-2 text-sm text-red-300">
          <ShieldAlert className="size-4 shrink-0" aria-hidden /> {error}
        </p>
      )}
      <button
        type="submit"
        className="group mt-6 flex w-full items-center justify-center gap-3 rounded-full bg-[rgb(var(--gr))] px-6 py-4 font-extrabold text-black shadow-[0_0_50px_rgb(var(--gr)/0.4)] transition hover:scale-[1.02] focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-white"
      >
        {ctaLabel}
        <ArrowRight className="size-5 transition group-hover:translate-x-1" aria-hidden />
      </button>
      <p className="mt-3 text-center text-[11px] text-white/40">Ao enviar, abrimos o seu WhatsApp com a mensagem pronta.</p>
    </form>
  );
}

/** Texto com as últimas `words` palavras na cor de destaque. */
function HighlightTail({ text, words }: { text: string; words: number }) {
  const parts = text.split(" ");
  if (parts.length <= words) return <span className="text-[rgb(var(--gr))]">{text}</span>;
  return (
    <>
      {parts.slice(0, -words).join(" ")} <span className="text-[rgb(var(--gr))]">{parts.slice(-words).join(" ")}</span>
    </>
  );
}

/* ─────────── Dores ─────────── */

function Problems({ system }: { system: SystemPageContent }) {
  return (
    <section className="mx-auto max-w-6xl px-6 py-24">
      <Reveal>
        <Eyebrow>O problema</Eyebrow>
        <h2 className="mt-6 max-w-3xl text-[clamp(2.2rem,5vw,4.2rem)] uppercase leading-[0.98]" style={DISPLAY}>
          <HighlightTail text={system.problemsTitle} words={3} />
        </h2>
      </Reveal>
      <div className="mt-12 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {system.problems.map((p, i) => (
          <Reveal key={i} delay={(i % 3) * 0.08}>
            <article className="h-full rounded-3xl border border-white/10 bg-white/[0.04] p-7 transition hover:border-[rgb(var(--gr)/0.5)]">
              <span className="grid size-10 place-items-center rounded-xl bg-[rgb(var(--gr)/0.15)] text-[rgb(var(--gr))]">
                <Flame className="size-5" aria-hidden />
              </span>
              <h3 className="mt-5 text-lg font-extrabold">{p.title}</h3>
              <p className="mt-2 text-sm leading-relaxed text-white/60">{p.text}</p>
            </article>
          </Reveal>
        ))}
      </div>
    </section>
  );
}

/* ─────────── Funcionalidades (texto + mockup) ─────────── */

function Feature({ feature, index, mockup }: { feature: SystemPageContent["features"][number]; index: number; mockup: MockupKind }) {
  const flip = index % 2 === 1;
  return (
    <section className="mx-auto max-w-6xl px-6 py-16">
      <div className={`grid items-center gap-12 lg:grid-cols-2 ${flip ? "lg:[&>*:first-child]:order-2" : ""}`}>
        <Reveal>
          <span className="text-sm font-bold uppercase tracking-[0.2em] text-[rgb(var(--gr))]">{String(index + 1).padStart(2, "0")}</span>
          <h2 className="mt-3 text-[clamp(2rem,4.5vw,3.6rem)] uppercase leading-[1]" style={DISPLAY}>
            {feature.title}
          </h2>
          {feature.text && <p className="mt-5 max-w-lg text-lg leading-relaxed text-white/65">{feature.text}</p>}
          {feature.bullets.length > 0 && (
            <ul className="mt-6 space-y-3">
              {feature.bullets.map((b, i) => (
                <li key={i} className="flex items-start gap-3 text-white/85">
                  <span className="mt-0.5 grid size-5 shrink-0 place-items-center rounded-full bg-[rgb(var(--gr))] text-black">
                    <Check className="size-3" strokeWidth={3} aria-hidden />
                  </span>
                  {b}
                </li>
              ))}
            </ul>
          )}
        </Reveal>
        <Reveal delay={0.15}>
          <Mockup kind={mockup} />
        </Reveal>
      </div>
    </section>
  );
}

/** Mockups ilustrativos em CSS (não são dados reais). */
function MockupHead({ title }: { title: string }) {
  return (
    <div className="mb-4 flex justify-between text-xs font-bold uppercase tracking-widest text-white/45">
      <span>{title}</span>
      <span>ilustração</span>
    </div>
  );
}

const MOCK_WRAP = "relative rounded-[28px] border border-white/10 bg-gradient-to-br from-white/[0.07] to-white/[0.02] p-5 shadow-2xl";

function Mockup({ kind }: { kind: MockupKind }) {
  const reduce = useReducedMotion();

  if (kind === "salao") {
    const mesas = [
      ["01", "livre"], ["02", "ocupada"], ["03", "ocupada"], ["04", "livre"],
      ["05", "conta"], ["06", "ocupada"], ["07", "livre"], ["08", "ocupada"],
    ];
    const color: Record<string, string> = {
      livre: "border-white/15 text-white/45",
      ocupada: "border-[rgb(var(--gr))] bg-[rgb(var(--gr)/0.15)] text-[rgb(var(--gr))]",
      conta: "border-emerald-400 bg-emerald-400/10 text-emerald-300",
    };
    return (
      <div className={MOCK_WRAP} aria-hidden>
        <MockupHead title="Salão" />
        <div className="grid grid-cols-4 gap-3">
          {mesas.map(([n, st]) => (
            <motion.div
              key={n}
              whileHover={reduce ? undefined : { scale: 1.06 }}
              className={`grid aspect-square place-items-center rounded-2xl border text-2xl ${color[st]}`}
              style={DISPLAY}
            >
              {n}
            </motion.div>
          ))}
        </div>
        <div className="mt-4 flex gap-4 text-[11px] text-white/45">
          <span>● Livre</span>
          <span className="text-[rgb(var(--gr))]">● Ocupada</span>
          <span className="text-emerald-300">● Pedindo a conta</span>
        </div>
      </div>
    );
  }

  if (kind === "pedido") {
    const rows = [["2x", "Picanha"], ["1x", "Farofa"], ["1x", "Vinagrete"]];
    return (
      <div className={MOCK_WRAP} aria-hidden>
        <MockupHead title="Pedido para a cozinha" />
        <div className="mx-auto max-w-xs rotate-[-1.5deg] rounded-md bg-[#F5EFE8] p-5 font-mono text-[13px] text-[#1b1511] shadow-xl">
          <div className="border-b border-dashed border-black/30 pb-2 text-center font-bold tracking-widest">PEDIDO · MESA 07</div>
          <ul className="space-y-1.5 py-3">
            {rows.map(([q, n]) => (
              <li key={n} className="flex gap-3">
                <span className="font-bold">{q}</span>
                {n}
              </li>
            ))}
          </ul>
          <div className="border-t border-dashed border-black/30 pt-2 text-xs">Obs.: carne ao ponto</div>
        </div>
      </div>
    );
  }

  if (kind === "garcom") {
    const items = [["2x", "Picanha"], ["1x", "Farofa"], ["3x", "Refrigerante"]];
    return (
      <div className={MOCK_WRAP} aria-hidden>
        <MockupHead title="Celular do garçom" />
        <div className="mx-auto w-60 rounded-[2rem] border-4 border-white/15 bg-[#0A0807] p-3 shadow-xl">
          <div className="mx-auto mb-3 h-1.5 w-16 rounded-full bg-white/15" />
          <div className="flex items-center justify-between px-1 text-sm font-extrabold">
            <span>Mesa 07</span>
            <span className="rounded-full bg-[rgb(var(--gr)/0.2)] px-2 py-0.5 text-[10px] text-[rgb(var(--gr))]">Ocupada</span>
          </div>
          <ul className="mt-3 space-y-2">
            {items.map(([q, n]) => (
              <li key={n} className="flex items-center gap-3 rounded-xl border border-white/10 bg-white/[0.04] px-3 py-2.5 text-sm">
                <span className="font-extrabold text-[rgb(var(--gr))]">{q}</span>
                {n}
              </li>
            ))}
          </ul>
          <div className="mt-4 rounded-full bg-[rgb(var(--gr))] py-2.5 text-center text-xs font-extrabold text-black">Enviar pedido</div>
        </div>
      </div>
    );
  }

  if (kind === "gestao") {
    const cards = ["Vendas do dia", "Caixa", "Fiado", "Estoque"];
    const bars = [38, 62, 48, 80, 70, 94, 66];
    return (
      <div className={MOCK_WRAP} aria-hidden>
        <MockupHead title="Painel do dono" />
        <div className="grid grid-cols-2 gap-3">
          {cards.map((c) => (
            <div key={c} className="rounded-2xl border border-white/10 bg-black/40 p-4">
              <div className="text-[11px] font-bold uppercase tracking-wider text-white/45">{c}</div>
              <div className="mt-3 h-3 w-2/3 rounded-full bg-[rgb(var(--gr)/0.5)]" />
            </div>
          ))}
        </div>
        <div className="mt-3 flex h-24 items-end gap-2 rounded-2xl border border-white/10 bg-black/40 p-3">
          {bars.map((h, i) => (
            <motion.div
              key={i}
              initial={reduce ? false : { height: 0 }}
              whileInView={{ height: `${h}%` }}
              viewport={{ once: true }}
              transition={{ duration: 0.8, delay: i * 0.07, ease: [0.22, 1, 0.36, 1] }}
              className="flex-1 rounded-t-lg bg-gradient-to-t from-[rgb(var(--gr)/0.35)] to-[rgb(var(--gr))]"
            />
          ))}
        </div>
      </div>
    );
  }

  if (kind === "caixa") {
    const rows: [string, string, boolean][] = [
      ["Abertura do caixa", "Registrada", true],
      ["Vendas do período", "Em andamento", true],
      ["Fechamento", "Pendente", false],
    ];
    return (
      <div className={MOCK_WRAP} aria-hidden>
        <MockupHead title="Caixa do PDV no painel" />
        <div className="space-y-3">
          {rows.map(([t, st, ok]) => (
            <div key={t} className="flex items-center gap-4 rounded-2xl border border-white/10 bg-black/40 p-4">
              <span className={`grid size-9 place-items-center rounded-xl ${ok ? "bg-emerald-400/15 text-emerald-300" : "bg-white/10 text-white/50"}`}>
                <Check className="size-4" aria-hidden />
              </span>
              <span className="text-sm font-extrabold">{t}</span>
              <span className={`ml-auto rounded-full px-3 py-1 text-[10px] font-bold uppercase ${ok ? "bg-emerald-400/15 text-emerald-300" : "bg-white/10 text-white/55"}`}>
                {st}
              </span>
            </div>
          ))}
        </div>
      </div>
    );
  }

  const bars = [38, 62, 48, 80, 70, 94, 66];
  return (
    <div className={MOCK_WRAP} aria-hidden>
      <MockupHead title="Faturamento" />
      <div className="flex h-44 items-end gap-3">
        {bars.map((h, i) => (
          <motion.div
            key={i}
            initial={reduce ? false : { height: 0 }}
            whileInView={{ height: `${h}%` }}
            viewport={{ once: true }}
            transition={{ duration: 0.8, delay: i * 0.07, ease: [0.22, 1, 0.36, 1] }}
            className="flex-1 rounded-t-xl bg-gradient-to-t from-[rgb(var(--gr)/0.35)] to-[rgb(var(--gr))]"
          />
        ))}
      </div>
      <div className="mt-3 flex justify-between text-[10px] uppercase tracking-wider text-white/35">
        {["Seg", "Ter", "Qua", "Qui", "Sex", "Sáb", "Dom"].map((d) => (
          <span key={d}>{d}</span>
        ))}
      </div>
    </div>
  );
}

/* ─────────── Integrações ─────────── */

function Integrations({ system }: { system: SystemPageContent }) {
  const { integrations } = system;
  return (
    <section className="mx-auto max-w-6xl px-6 py-24 text-center">
      <Reveal>
        <h2 className="mx-auto max-w-3xl text-[clamp(2rem,4.5vw,3.6rem)] uppercase leading-[1]" style={DISPLAY}>
          {integrations.title}
        </h2>
        <p className="mx-auto mt-5 max-w-2xl text-white/65">{integrations.text}</p>
      </Reveal>
      {integrations.items.length > 0 && (
        <div className="mt-12 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
          {integrations.items.map((it, i) => (
            <Reveal key={i} delay={i * 0.07}>
              <div className="flex h-full items-center justify-center gap-3 rounded-2xl border border-white/10 bg-white/[0.04] px-6 py-8 text-lg font-extrabold">
                <Link2 className="size-5 text-[rgb(var(--gr))]" aria-hidden /> {it}
              </div>
            </Reveal>
          ))}
        </div>
      )}
    </section>
  );
}

/* ─────────── Números / depoimentos / SEO ─────────── */

function Stats({ stats }: { stats: SystemPageContent["stats"] }) {
  return (
    <section className="bg-[rgb(var(--gr))] px-6 py-16 text-black">
      <div className="mx-auto grid max-w-6xl gap-8 text-center sm:grid-cols-3">
        {stats.map((s, i) => (
          <div key={i}>
            <div className="text-6xl" style={DISPLAY}>
              <Counter value={s.value} />
            </div>
            <div className="mt-2 text-sm font-bold uppercase tracking-wider">{s.label}</div>
          </div>
        ))}
      </div>
    </section>
  );
}

function Voices({ items }: { items: SystemPageContent["testimonials"] }) {
  return (
    <section className="mx-auto max-w-6xl px-6 py-24">
      <Reveal>
        <Eyebrow>Depoimentos</Eyebrow>
        <h2 className="mt-6 text-[clamp(2rem,4.5vw,3.6rem)] uppercase" style={DISPLAY}>
          O que dizem os donos de churrascaria
        </h2>
      </Reveal>
      <div className="mt-10 grid gap-5 md:grid-cols-3">
        {items.map((t, i) => (
          <Reveal key={i} delay={i * 0.08}>
            <figure className="h-full rounded-3xl border border-white/10 bg-white/[0.04] p-7">
              <blockquote className="leading-relaxed text-white/85">“{t.quote}”</blockquote>
              <figcaption className="mt-5 text-sm">
                <strong className="text-[rgb(var(--gr))]">{t.name}</strong>
                {t.role && <span className="text-white/50"> · {t.role}</span>}
              </figcaption>
            </figure>
          </Reveal>
        ))}
      </div>
    </section>
  );
}

function SeoText({ system }: { system: SystemPageContent }) {
  return (
    <section className="mx-auto max-w-3xl px-6 pb-24">
      <Reveal>
        <h2 className="text-[clamp(1.8rem,3.5vw,2.8rem)] uppercase leading-[1.05]" style={DISPLAY}>
          {system.seo.title}
        </h2>
        <div className="mt-6 space-y-5 leading-relaxed text-white/65">
          {system.seo.paragraphs.map((p, i) => (
            <p key={i}>{p}</p>
          ))}
        </div>
      </Reveal>
    </section>
  );
}
