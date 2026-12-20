"use client";

import { useEffect, useRef, useState } from "react";
import { AnimatePresence, motion, useInView, useMotionValueEvent, useReducedMotion, useScroll, useTransform } from "framer-motion";
import { ArrowRight, Check, ChevronDown, Flame, Layers, Mail, MessageCircle, Sparkles, X } from "lucide-react";
import type { SiteContent } from "./content";

import { BODY, DISPLAY, rgb } from "./theme";
import { SiteNav, useBase } from "./SiteNav";

export function GrowthSite({ content }: { content: SiteContent }) {
  const { theme, hero, metrics, layers, modules, testimonials, faq, contact, home, pricing } = content;
  const wa = contact.whatsapp ? `https://wa.me/${contact.whatsapp}?text=${encodeURIComponent("Quero conhecer a infraestrutura ChefGrowth")}` : "";
  const cta = wa || (contact.email ? `mailto:${contact.email}` : "#camadas");

  return (
    <main
      style={{ ...BODY, ["--gr" as string]: rgb(theme.accent) }}
      className="relative min-h-screen overflow-x-clip bg-[#0A0807] text-[#F5EFE8] selection:bg-[rgb(var(--gr))] selection:text-black"
    >
      <Grain />
      <SiteNav ctaHref={cta} />
      <Hero hero={wa || contact.email ? { ...hero, ctaLabel: "Falar com a gente" } : hero} note={home.heroNote} ctaHref={wa || (contact.email ? `mailto:${contact.email}` : hero.ctaUrl)} />
      {home.facts.length > 0 && <Facts items={home.facts} />}
      <Why title={home.whyTitle} items={home.why} />
      <BeforeAfter title={home.compareTitle} compare={pricing.compare} />
      <Solutions title={home.solutionsTitle} items={home.solutions} />
      <Marquee items={[...layers.map((l) => l.title), ...modules.map((m) => m.title)]} />
      {metrics.length > 0 && <Metrics metrics={metrics} />}
      <LayersSection layers={layers} />
      {testimonials.length > 0 && <Testimonials items={testimonials} />}
      {faq.length > 0 && <Faq items={faq} />}
      <FinalCta ctaHref={cta} contact={contact} />
    </main>
  );
}

/* ─────────── Fundo ─────────── */

export function Grain() {
  return (
    <div
      aria-hidden
      className="pointer-events-none fixed inset-0 z-50 opacity-[0.06] mix-blend-overlay"
      style={{
        backgroundImage:
          "url(\"data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='160' height='160'><filter id='n'><feTurbulence type='fractalNoise' baseFrequency='.9' numOctaves='2'/></filter><rect width='100%' height='100%' filter='url(%23n)'/></svg>\")",
      }}
    />
  );
}

export function Reveal({ children, delay = 0, className = "" }: { children: React.ReactNode; delay?: number; className?: string }) {
  const reduce = useReducedMotion();
  return (
    <motion.div
      className={className}
      initial={reduce ? false : { opacity: 0, y: 36 }}
      whileInView={{ opacity: 1, y: 0 }}
      viewport={{ once: true, margin: "-80px" }}
      transition={{ duration: 0.7, delay, ease: [0.22, 1, 0.36, 1] }}
    >
      {children}
    </motion.div>
  );
}

export function Eyebrow({ children }: { children: React.ReactNode }) {
  return (
    <span className="inline-flex items-center gap-2 rounded-full border border-[rgb(var(--gr)/0.35)] bg-[rgb(var(--gr)/0.08)] px-4 py-1.5 text-xs font-bold uppercase tracking-[0.18em] text-[rgb(var(--gr))]">
      <Flame className="size-3.5" aria-hidden /> {children}
    </span>
  );
}

/* ─────────── Hero ─────────── */

function Hero({ hero, note, ctaHref }: { hero: SiteContent["hero"]; note: string; ctaHref: string }) {
  const base = useBase();
  const reduce = useReducedMotion();
  const ref = useRef<HTMLElement>(null);
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start start", "end start"] });
  const y = useTransform(scrollYProgress, [0, 1], [0, 140]);
  const words = hero.title.split(" ");

  return (
    <section ref={ref} className="relative grid min-h-screen place-items-center px-6 pb-24 pt-36">
      {/* brasas */}
      <div aria-hidden className="absolute inset-0 -z-0 overflow-hidden">
        <div className="absolute left-1/2 top-[-10%] size-[900px] -translate-x-1/2 rounded-full bg-[rgb(var(--gr)/0.28)] blur-[160px]" />
        <div className="absolute bottom-[-20%] right-[-10%] size-[600px] rounded-full bg-[#ff2d00]/20 blur-[140px]" />
        <div
          className="absolute inset-0 opacity-[0.12]"
          style={{
            backgroundImage: "linear-gradient(rgb(255 255 255/.5) 1px,transparent 1px),linear-gradient(90deg,rgb(255 255 255/.5) 1px,transparent 1px)",
            backgroundSize: "64px 64px",
            maskImage: "radial-gradient(ellipse at 50% 30%, black, transparent 70%)",
          }}
        />
      </div>

      <motion.div style={reduce ? undefined : { y }} className="relative z-10 mx-auto grid max-w-6xl items-center gap-14 lg:grid-cols-[1.15fr_0.85fr]">
        <div>
          <Reveal>
            <Eyebrow>{hero.eyebrow}</Eyebrow>
          </Reveal>
          <h1 className="mt-7 text-[clamp(3rem,9vw,7.5rem)] uppercase leading-[0.92]" style={DISPLAY}>
            {words.map((w, i) => (
              <span key={i}>
                <span className="inline-block overflow-hidden align-bottom">
                  <motion.span
                    className={`inline-block ${i === words.length - 1 ? "text-[rgb(var(--gr))]" : ""}`}
                    initial={reduce ? false : { y: "110%" }}
                    animate={{ y: 0 }}
                    transition={{ duration: 0.8, delay: 0.15 + i * 0.09, ease: [0.22, 1, 0.36, 1] }}
                  >
                    {w}
                  </motion.span>
                </span>{" "}
              </span>
            ))}
          </h1>
          <Reveal delay={0.5}>
            <p className="mt-7 max-w-xl text-lg leading-relaxed text-white/70">{hero.subtitle}</p>
            <div className="mt-9 flex flex-wrap items-center gap-4">
              <a
                href={ctaHref}
                className="group inline-flex items-center gap-3 rounded-full bg-[rgb(var(--gr))] px-8 py-4 text-base font-extrabold text-black shadow-[0_0_60px_rgb(var(--gr)/0.45)] transition hover:scale-[1.03]"
              >
                {hero.ctaLabel}
                <ArrowRight className="size-5 transition group-hover:translate-x-1" aria-hidden />
              </a>
              <a href={`${base}/planos`} className="rounded-full border border-white/20 px-7 py-4 text-sm font-bold text-white/80 transition hover:border-white/50 hover:text-white">
                Ver planos
              </a>
            </div>
            {note && <p className="mt-4 text-sm text-white/50">{note}</p>}
          </Reveal>
        </div>
        <Reveal delay={0.35}>
          <LiveOrders />
        </Reveal>
      </motion.div>

      <a href="#camadas" aria-label="Rolar" className="absolute bottom-8 left-1/2 -translate-x-1/2 text-white/40">
        <ChevronDown className="size-7 animate-bounce" aria-hidden />
      </a>
    </section>
  );
}

/** Painel de demonstração: pedidos chegando, só ilustração do fluxo (não são dados reais). */
const SAMPLE_ORDERS = [
  ["Mesa 12", "2x Smash Duplo · 1x Batata"],
  ["Delivery", "Pizza Calabresa G"],
  ["Balcão", "3x Pastel · Suco"],
  ["Mesa 04", "Picanha para 2"],
  ["Delivery", "Combo Família"],
  ["Mesa 07", "Risoto de Cogumelos"],
];

function LiveOrders() {
  const reduce = useReducedMotion();
  const [n, setN] = useState(7);
  useEffect(() => {
    if (reduce) return;
    const t = setInterval(() => setN((v) => v + 1), 2200);
    return () => clearInterval(t);
  }, [reduce]);
  const shown = [0, 1, 2, 3].map((k) => ({ id: n - k, o: SAMPLE_ORDERS[(n - k) % SAMPLE_ORDERS.length] }));

  return (
    <div className="relative rounded-[28px] border border-white/10 bg-white/[0.04] p-5 shadow-2xl backdrop-blur-xl">
      <div className="mb-4 flex items-center justify-between text-xs font-bold uppercase tracking-widest text-white/50">
        <span className="flex items-center gap-2">
          <span className="relative flex size-2.5">
            <span className="absolute inline-flex size-full animate-ping rounded-full bg-emerald-400 opacity-70" />
            <span className="relative inline-flex size-2.5 rounded-full bg-emerald-400" />
          </span>
          Pedidos ao vivo
        </span>
        <span>demonstração</span>
      </div>
      <ul className="space-y-3">
        <AnimatePresence initial={false} mode="popLayout">
          {shown.map(({ id, o }, i) => (
            <motion.li
              key={id}
              layout
              initial={{ opacity: 0, y: -30, scale: 0.96 }}
              animate={{ opacity: 1 - i * 0.2, y: 0, scale: 1 }}
              exit={{ opacity: 0, scale: 0.94 }}
              transition={{ type: "spring", stiffness: 260, damping: 26 }}
              className="flex items-center gap-4 rounded-2xl border border-white/10 bg-black/40 px-4 py-3.5"
            >
              <span className="grid size-11 shrink-0 place-items-center rounded-xl bg-[rgb(var(--gr)/0.18)] text-sm font-black text-[rgb(var(--gr))]">
                #{String(id).padStart(3, "0")}
              </span>
              <span className="min-w-0">
                <span className="block text-sm font-extrabold">{o[0]}</span>
                <span className="block truncate text-xs text-white/55">{o[1]}</span>
              </span>
              <span className="ml-auto rounded-full bg-emerald-400/15 px-2.5 py-1 text-[10px] font-bold uppercase text-emerald-300">Novo</span>
            </motion.li>
          ))}
        </AnimatePresence>
      </ul>
    </div>
  );
}

/* ─────────── Marquee ─────────── */

function Marquee({ items }: { items: string[] }) {
  const reduce = useReducedMotion();
  const row = [...items, ...items];
  return (
    <div aria-hidden className="relative overflow-hidden border-y border-white/10 bg-white/[0.02] py-5">
      <motion.div
        className="flex w-max gap-12 whitespace-nowrap text-3xl uppercase text-white/25"
        style={DISPLAY}
        animate={reduce ? undefined : { x: ["0%", "-50%"] }}
        transition={{ duration: 30, ease: "linear", repeat: Infinity }}
      >
        {row.map((t, i) => (
          <span key={i} className="flex items-center gap-12">
            {t} <Sparkles className="size-5 text-[rgb(var(--gr))]" />
          </span>
        ))}
      </motion.div>
    </div>
  );
}

/* ─────────── Métricas ─────────── */

export function Counter({ value }: { value: string }) {
  const ref = useRef<HTMLSpanElement>(null);
  const inView = useInView(ref, { once: true });
  const reduce = useReducedMotion();
  const m = value.match(/^(\D*)(\d+(?:[.,]\d+)?)(.*)$/);
  const target = m ? parseFloat(m[2].replace(",", ".")) : NaN;
  const [v, setV] = useState(reduce || !m ? target : 0);

  useEffect(() => {
    if (!inView || reduce || !m) return;
    let raf = 0;
    const t0 = performance.now();
    const tick = (t: number) => {
      const p = Math.min((t - t0) / 1400, 1);
      setV(target * (1 - Math.pow(1 - p, 3)));
      if (p < 1) raf = requestAnimationFrame(tick);
    };
    raf = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(raf);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [inView]);

  if (!m) return <span ref={ref}>{value}</span>;
  const decimals = m[2].includes(".") || m[2].includes(",") ? 1 : 0;
  return (
    <span ref={ref}>
      {m[1]}
      {v.toFixed(decimals).replace(".", ",")}
      {m[3]}
    </span>
  );
}

function Metrics({ metrics }: { metrics: SiteContent["metrics"] }) {
  return (
    <section className="mx-auto grid max-w-6xl gap-px overflow-hidden rounded-3xl border border-white/10 bg-white/10 px-0 sm:grid-cols-3 md:mt-24 mt-16 mx-6 lg:mx-auto">
      {metrics.map((m, i) => (
        <Reveal key={i} delay={i * 0.1} className="bg-[#0A0807] px-8 py-12 text-center">
          <div className="text-7xl text-[rgb(var(--gr))]" style={DISPLAY}>
            <Counter value={m.value} />
          </div>
          <div className="mt-3 text-sm font-bold uppercase tracking-widest text-white/55">{m.label}</div>
        </Reveal>
      ))}
    </section>
  );
}

/* ─────────── As camadas (scroll interativo) ─────────── */

function LayersSection({ layers }: { layers: SiteContent["layers"] }) {
  const ref = useRef<HTMLElement>(null);
  const reduce = useReducedMotion();
  const [active, setActive] = useState(0);
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start start", "end end"] });
  useMotionValueEvent(scrollYProgress, "change", (p) => {
    if (reduce) return;
    setActive(Math.min(layers.length - 1, Math.max(0, Math.floor(p * layers.length))));
  });
  // Camada mais "funda" embaixo: Dados na base, Governança no topo do empilhado.
  return (
    <section id="camadas" ref={ref} style={{ height: reduce ? "auto" : `${layers.length * 70 + 40}vh` }} className="relative">
      <div className={`${reduce ? "py-24" : "sticky top-0 h-screen"} mx-auto grid max-w-6xl items-center gap-12 px-6 lg:grid-cols-2`}>
        <div>
          <Reveal>
            <Eyebrow>A infraestrutura</Eyebrow>
            <h2 className="mt-6 text-[clamp(2.5rem,6vw,5rem)] uppercase leading-[0.95]" style={DISPLAY}>
              {layers.length} camadas. <span className="text-[rgb(var(--gr))]">Uma operação.</span>
            </h2>
          </Reveal>
          <div className="mt-10 min-h-[170px]">
            <AnimatePresence mode="wait">
              <motion.div
                key={active}
                initial={{ opacity: 0, y: 24 }}
                animate={{ opacity: 1, y: 0 }}
                exit={{ opacity: 0, y: -16 }}
                transition={{ duration: 0.35 }}
              >
                <div className="text-sm font-bold uppercase tracking-[0.2em] text-[rgb(var(--gr))]">
                  Camada {String(active + 1).padStart(2, "0")}
                </div>
                <div className="mt-2 text-5xl uppercase" style={DISPLAY}>
                  {layers[active].title}
                </div>
                <p className="mt-4 max-w-md text-lg leading-relaxed text-white/70">{layers[active].text}</p>
              </motion.div>
            </AnimatePresence>
          </div>
        </div>

        <div className="flex flex-col-reverse gap-3" role="list">
          {layers.map((l, i) => {
            const on = i === active;
            const reached = i <= active;
            return (
              <button
                key={l.id || i}
                role="listitem"
                onClick={() => setActive(i)}
                className="relative flex items-center gap-5 rounded-2xl border px-6 py-5 text-left transition-all duration-500"
                style={{
                  borderColor: on ? "rgb(var(--gr))" : "rgb(255 255 255 / 0.1)",
                  background: reached ? `rgb(var(--gr) / ${on ? 0.22 : 0.07})` : "rgb(255 255 255 / 0.02)",
                  boxShadow: on ? "0 0 60px rgb(var(--gr) / 0.35)" : "none",
                  transform: on ? "scale(1.04)" : "scale(1)",
                }}
              >
                <Layers className={`size-6 shrink-0 ${reached ? "text-[rgb(var(--gr))]" : "text-white/30"}`} aria-hidden />
                <span className="text-2xl uppercase" style={DISPLAY}>
                  {l.title}
                </span>
                <span className="ml-auto text-xs font-bold text-white/40">{String(i + 1).padStart(2, "0")}</span>
              </button>
            );
          })}
        </div>
      </div>
    </section>
  );
}

/* ─────────── Aplicações (bento) ─────────── */

function Facts({ items }: { items: string[] }) {
  return (
    <section aria-label="Resumo" className="px-6 pb-8">
      <ul className="mx-auto flex max-w-6xl flex-wrap justify-center gap-3">
        {items.map((f) => (
          <li key={f} className="flex items-center gap-2 rounded-full border border-white/10 bg-white/[0.04] px-5 py-2.5 text-sm font-bold text-white/80">
            <Check className="size-4 text-[rgb(var(--gr))]" aria-hidden />
            {f}
          </li>
        ))}
      </ul>
    </section>
  );
}

function Why({ title, items }: { title: string; items: SiteContent["home"]["why"] }) {
  return (
    <section className="mx-auto max-w-6xl px-6 py-24">
      <Reveal>
        <h2 className="text-center text-[clamp(2.2rem,5vw,4rem)] uppercase leading-[0.98]" style={DISPLAY}>
          {title}
        </h2>
      </Reveal>
      <div className="mt-12 grid gap-5 md:grid-cols-3">
        {items.map((w, i) => (
          <Reveal key={w.title} delay={i * 0.08} className="rounded-3xl border border-white/10 bg-gradient-to-br from-white/[0.06] to-transparent p-8">
            <span className="text-5xl text-[rgb(var(--gr))]" style={DISPLAY}>
              {String(i + 1).padStart(2, "0")}
            </span>
            <h3 className="mt-4 text-2xl uppercase" style={DISPLAY}>
              {w.title}
            </h3>
            <p className="mt-2 leading-relaxed text-white/65">{w.text}</p>
          </Reveal>
        ))}
      </div>
    </section>
  );
}

function BeforeAfter({ title, compare }: { title: string; compare: SiteContent["pricing"]["compare"] }) {
  return (
    <section className="mx-auto max-w-5xl px-6 pb-24">
      <Reveal>
        <h2 className="text-center text-[clamp(2.2rem,5vw,4rem)] uppercase leading-[0.98]" style={DISPLAY}>
          {title}
        </h2>
      </Reveal>
      <div className="mt-12 grid gap-5 md:grid-cols-2">
        <Reveal className="rounded-3xl border border-white/10 bg-white/[0.02] p-8">
          <h3 className="text-2xl uppercase text-white/60" style={DISPLAY}>
            {compare.withoutTitle}
          </h3>
          <ul className="mt-5 space-y-3">
            {compare.without.map((x) => (
              <li key={x} className="flex items-start gap-3 text-sm text-white/60">
                <X className="mt-0.5 size-5 shrink-0 text-white/35" aria-hidden />
                {x}
              </li>
            ))}
          </ul>
        </Reveal>
        <Reveal delay={0.08} className="rounded-3xl border border-[rgb(var(--gr)/0.5)] bg-[rgb(var(--gr)/0.08)] p-8">
          <h3 className="text-2xl uppercase text-[rgb(var(--gr))]" style={DISPLAY}>
            {compare.withTitle}
          </h3>
          <ul className="mt-5 space-y-3">
            {compare.with.map((x) => (
              <li key={x} className="flex items-start gap-3 text-sm font-semibold">
                <Check className="mt-0.5 size-5 shrink-0 text-[rgb(var(--gr))]" aria-hidden />
                {x}
              </li>
            ))}
          </ul>
        </Reveal>
      </div>
    </section>
  );
}

function Solutions({ title, items }: { title: string; items: SiteContent["home"]["solutions"] }) {
  const base = useBase();
  return (
    <section id="aplicacoes" className="mx-auto max-w-6xl px-6 pb-24">
      <Reveal>
        <h2 className="text-center text-[clamp(2.2rem,5vw,4rem)] uppercase leading-[0.98]" style={DISPLAY}>
          {title}
        </h2>
      </Reveal>
      <div className="mt-12 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        {items.map((m, i) => (
          <Reveal key={m.href} delay={i * 0.07}>
            <a
              href={`${base}${m.href}`}
              className="group relative flex h-full min-h-56 flex-col justify-end overflow-hidden rounded-3xl border border-white/10 bg-gradient-to-br from-white/[0.06] to-transparent p-7 transition duration-500 hover:border-[rgb(var(--gr)/0.6)]"
            >
              <div className="absolute -right-10 -top-10 size-56 rounded-full bg-[rgb(var(--gr)/0.25)] opacity-0 blur-3xl transition duration-500 group-hover:opacity-100" aria-hidden />
              <h3 className="text-2xl uppercase leading-tight" style={DISPLAY}>
                {m.title}
              </h3>
              <p className="mt-2 text-sm text-white/65">{m.text}</p>
              <span className="mt-4 inline-flex items-center gap-2 text-sm font-bold text-[rgb(var(--gr))]">
                Saiba mais <ArrowRight className="size-4 transition group-hover:translate-x-1" aria-hidden />
              </span>
            </a>
          </Reveal>
        ))}
      </div>
    </section>
  );
}

/* ─────────── Depoimentos ─────────── */

function Testimonials({ items }: { items: SiteContent["testimonials"] }) {
  return (
    <section className="mx-auto max-w-6xl px-6 pb-28">
      <Reveal>
        <Eyebrow>Quem usa</Eyebrow>
      </Reveal>
      <div className="mt-10 grid gap-5 md:grid-cols-2">
        {items.map((t, i) => (
          <Reveal key={i} delay={i * 0.08}>
            <figure className="h-full rounded-3xl border border-white/10 bg-white/[0.04] p-8">
              <blockquote className="text-xl leading-relaxed">“{t.quote}”</blockquote>
              <figcaption className="mt-6 text-sm">
                <strong className="text-[rgb(var(--gr))]">{t.name}</strong>
                {t.role && <span className="text-white/55"> · {t.role}</span>}
              </figcaption>
            </figure>
          </Reveal>
        ))}
      </div>
    </section>
  );
}

/* ─────────── FAQ ─────────── */

export function Faq({ items }: { items: SiteContent["faq"] }) {
  const [open, setOpen] = useState<number | null>(0);
  return (
    <section id="faq" className="mx-auto max-w-3xl px-6 pb-28">
      <Reveal>
        <h2 className="text-center text-[clamp(2.2rem,5vw,4rem)] uppercase" style={DISPLAY}>
          Perguntas frequentes
        </h2>
      </Reveal>
      <div className="mt-12 divide-y divide-white/10 rounded-3xl border border-white/10 bg-white/[0.03]">
        {items.map((f, i) => {
          const on = open === i;
          return (
            <div key={i}>
              <button
                aria-expanded={on}
                onClick={() => setOpen(on ? null : i)}
                className="flex w-full items-center justify-between gap-4 px-7 py-6 text-left text-lg font-bold"
              >
                {f.q}
                <ChevronDown className={`size-5 shrink-0 text-[rgb(var(--gr))] transition ${on ? "rotate-180" : ""}`} aria-hidden />
              </button>
              <AnimatePresence initial={false}>
                {on && (
                  <motion.div initial={{ height: 0, opacity: 0 }} animate={{ height: "auto", opacity: 1 }} exit={{ height: 0, opacity: 0 }} className="overflow-hidden">
                    <p className="px-7 pb-6 leading-relaxed text-white/65">{f.a}</p>
                  </motion.div>
                )}
              </AnimatePresence>
            </div>
          );
        })}
      </div>
    </section>
  );
}

/* ─────────── CTA final ─────────── */

export function FinalCta({ ctaHref, contact }: { ctaHref: string; contact: SiteContent["contact"] }) {
  return (
    <section className="relative px-6 pb-16">
      <Reveal className="relative mx-auto max-w-6xl overflow-hidden rounded-[40px] border border-[rgb(var(--gr)/0.4)] bg-gradient-to-br from-[rgb(var(--gr)/0.35)] via-[rgb(var(--gr)/0.08)] to-transparent px-8 py-24 text-center">
        <div aria-hidden className="absolute left-1/2 top-0 size-[600px] -translate-x-1/2 -translate-y-1/2 rounded-full bg-[rgb(var(--gr)/0.4)] blur-[140px]" />
        <h2 className="relative text-[clamp(2.5rem,7vw,6rem)] uppercase leading-[0.95]" style={DISPLAY}>
          Seu restaurante merece
          <br />
          uma infraestrutura.
        </h2>
        <div className="relative mt-10 flex flex-wrap items-center justify-center gap-4">
          <a href={ctaHref} className="inline-flex items-center gap-3 rounded-full bg-[rgb(var(--gr))] px-9 py-4 font-extrabold text-black transition hover:scale-[1.03]">
            {contact.whatsapp ? <MessageCircle className="size-5" aria-hidden /> : <Mail className="size-5" aria-hidden />}
            Falar com a gente
          </a>
        </div>
      </Reveal>
      <footer className="mx-auto mt-10 max-w-6xl text-center text-xs text-white/40">
        © {new Date().getFullYear()} ChefGrowth · uma infraestrutura FGA
      </footer>
    </section>
  );
}
