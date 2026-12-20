"use client";

import { useEffect, useRef, useState } from "react";
import { AnimatePresence, motion } from "framer-motion";
import { ArrowRight, Check, MessageCircle, X } from "lucide-react";
import type { PricingPlan, SiteContent } from "./content";
import { BODY, DISPLAY, rgb } from "./theme";
import { SiteNav } from "./SiteNav";
import { Eyebrow, Faq, FinalCta, Grain, Reveal } from "./GrowthSite";

export function PricingPage({ content }: { content: SiteContent }) {
  const { theme, contact, pricing: p } = content;
  const [annual, setAnnual] = useState(false);
  const [builderOpen, setBuilderOpen] = useState(false);
  const builderBtn = useRef<HTMLButtonElement>(null);
  const base = contact.whatsapp ? `https://wa.me/${contact.whatsapp}` : "";
  const link = (text: string) => (base ? `${base}?text=${encodeURIComponent(text)}` : contact.email ? `mailto:${contact.email}` : "");
  const cta = link("Olá! Quero conhecer os planos da ChefGrowth.");
  const hasAnnual = p.plans.some((x) => x.annualPrice);

  return (
    <main
      style={{ ...BODY, ["--gr" as string]: rgb(theme.accent) }}
      className="relative min-h-screen overflow-x-clip bg-[#0A0807] text-[#F5EFE8] selection:bg-[rgb(var(--gr))] selection:text-black"
    >
      <Grain />
      <SiteNav ctaHref={cta || "#plano"} />

      <section className="relative px-6 pb-12 pt-36 text-center">
        <div aria-hidden className="absolute inset-0 overflow-hidden">
          <div className="absolute left-1/2 top-[-20%] size-[800px] -translate-x-1/2 rounded-full bg-[rgb(var(--gr)/0.25)] blur-[160px]" />
        </div>
        <div className="relative z-10 mx-auto max-w-3xl">
          <Reveal>
            <Eyebrow>{p.hero.eyebrow}</Eyebrow>
          </Reveal>
          <Reveal delay={0.1}>
            <h1 className="mt-6 text-[clamp(2.6rem,6.5vw,5.5rem)] uppercase leading-[0.96]" style={DISPLAY}>
              {p.hero.title}
            </h1>
            <p className="mx-auto mt-6 max-w-xl text-lg leading-relaxed text-white/70">{p.hero.subtitle}</p>
          </Reveal>
        </div>
      </section>

      <section id="plano" className="relative px-6 pb-16">
        {hasAnnual && (
          <div role="group" aria-label="Periodicidade" className="mx-auto mb-10 flex w-fit rounded-full border border-white/15 bg-white/[0.04] p-1 text-sm font-bold">
            {[
              [false, "Mensal"],
              [true, "Anual"],
            ].map(([v, l]) => (
              <button
                key={String(l)}
                aria-pressed={annual === v}
                onClick={() => setAnnual(v as boolean)}
                className={`rounded-full px-6 py-2 transition ${annual === v ? "bg-[rgb(var(--gr))] text-black" : "text-white/70 hover:text-white"}`}
              >
                {l as string}
              </button>
            ))}
          </div>
        )}
        <div className="mx-auto grid max-w-6xl items-stretch gap-5 lg:grid-cols-3">
          {p.plans.map((pl, i) => (
            <PlanCard key={pl.name} plan={pl} annual={annual} order={i} href={link(`Olá! Quero o plano ${pl.name} da ChefGrowth.`)} />
          ))}
        </div>
        <Reveal className="mx-auto mt-8 flex max-w-6xl flex-wrap items-center justify-between gap-4 rounded-3xl border border-white/10 bg-white/[0.03] p-6">
          <div>
            <h2 className="text-lg font-extrabold">{p.custom.title}</h2>
            <p className="text-sm text-white/60">{p.custom.text}</p>
          </div>
          <button
            ref={builderBtn}
            onClick={() => setBuilderOpen(true)}
            className="rounded-full border border-white/25 px-6 py-3 text-sm font-bold transition hover:border-[rgb(var(--gr))] hover:text-[rgb(var(--gr))]"
          >
            {p.custom.ctaLabel}
          </button>
        </Reveal>
        <p className="mx-auto mt-6 max-w-6xl text-center text-xs text-white/45">Pagamento por Pix. Cancelamento fácil a qualquer momento.</p>
      </section>

      <PlanBuilder
        open={builderOpen}
        builder={p.builder}
        contact={contact}
        onClose={() => {
          setBuilderOpen(false);
          builderBtn.current?.focus();
        }}
      />

      {p.comparison.groups.length > 0 && <ComparisonTable comparison={p.comparison} plans={p.plans} />}

      <section className="px-6 pb-24">
        <div className="mx-auto grid max-w-5xl gap-5 md:grid-cols-2">
          <Reveal className="rounded-3xl border border-white/10 bg-white/[0.02] p-8">
            <h3 className="text-2xl uppercase text-white/60" style={DISPLAY}>
              {p.compare.withoutTitle}
            </h3>
            <ul className="mt-5 space-y-3">
              {p.compare.without.map((x) => (
                <li key={x} className="flex items-start gap-3 text-sm text-white/60">
                  <X className="mt-0.5 size-5 shrink-0 text-white/35" aria-hidden />
                  {x}
                </li>
              ))}
            </ul>
          </Reveal>
          <Reveal delay={0.08} className="rounded-3xl border border-[rgb(var(--gr)/0.5)] bg-[rgb(var(--gr)/0.08)] p-8">
            <h3 className="text-2xl uppercase text-[rgb(var(--gr))]" style={DISPLAY}>
              {p.compare.withTitle}
            </h3>
            <ul className="mt-5 space-y-3">
              {p.compare.with.map((x) => (
                <li key={x} className="flex items-start gap-3 text-sm font-semibold">
                  <Check className="mt-0.5 size-5 shrink-0 text-[rgb(var(--gr))]" aria-hidden />
                  {x}
                </li>
              ))}
            </ul>
          </Reveal>
        </div>
      </section>

      {p.steps.length > 0 && (
        <section className="px-6 pb-24">
          <div className="mx-auto max-w-5xl">
            <Reveal>
              <h2 className="text-center text-[clamp(2rem,4.5vw,3.6rem)] uppercase" style={DISPLAY}>
                Como começar
              </h2>
            </Reveal>
            <ol className="mt-12 grid gap-5 md:grid-cols-3">
              {p.steps.map((s, i) => (
                <Reveal key={s.title} delay={i * 0.08} className="rounded-3xl border border-white/10 bg-white/[0.03] p-7">
                  <span className="text-5xl text-[rgb(var(--gr))]" style={DISPLAY}>
                    {String(i + 1).padStart(2, "0")}
                  </span>
                  <h3 className="mt-3 text-lg font-extrabold">{s.title}</h3>
                  <p className="mt-2 text-sm leading-relaxed text-white/65">{s.text}</p>
                </Reveal>
              ))}
            </ol>
          </div>
        </section>
      )}

      {p.faq.length > 0 && <Faq items={p.faq} />}
      <FinalCta ctaHref={cta || "#plano"} contact={contact} />
    </main>
  );
}

function PlanCard({ plan, annual, order, href }: { plan: PricingPlan; annual: boolean; order: number; href: string }) {
  const useAnnual = annual && !!plan.annualPrice;
  const price = useAnnual ? plan.annualPrice : plan.price;
  const numeric = /^[\d.,]+$/.test(price);
  return (
    <Reveal
      delay={order * 0.08}
      className={`relative flex flex-col rounded-[32px] border p-8 ${
        plan.highlight
          ? "border-[rgb(var(--gr))] bg-gradient-to-br from-[rgb(var(--gr)/0.18)] to-white/[0.03] shadow-[0_0_80px_rgb(var(--gr)/0.18)] lg:-my-4 lg:py-12"
          : "border-white/10 bg-white/[0.03]"
      }`}
    >
      {plan.badge && (
        <span className="absolute right-6 top-0 -translate-y-1/2 rounded-full bg-[rgb(var(--gr))] px-3 py-1 text-[10px] font-extrabold uppercase tracking-wider text-black">
          {plan.badge}
        </span>
      )}
      <h2 className="text-3xl uppercase" style={DISPLAY}>
        {plan.name}
      </h2>
      <p className="mt-1 min-h-10 text-sm text-white/60">{plan.tagline}</p>
      <div className="mt-6 flex items-end gap-2">
        {numeric && <span className="pb-2 text-lg font-bold text-white/60">R$</span>}
        <span className={numeric ? "text-6xl leading-none" : "text-4xl leading-none"} style={DISPLAY}>
          {price}
        </span>
        {numeric && plan.period && <span className="pb-1 text-sm font-bold text-white/60">{plan.period}</span>}
      </div>
      <p className="mt-2 min-h-5 text-xs text-white/50">{useAnnual ? plan.annualNote : ""}</p>
      {href ? (
        <a
          href={href}
          className={`mt-6 flex items-center justify-center gap-2 rounded-full px-6 py-3.5 text-sm font-extrabold transition hover:scale-[1.02] ${
            plan.highlight ? "bg-[rgb(var(--gr))] text-black" : "border border-white/25 hover:border-[rgb(var(--gr))]"
          }`}
        >
          <MessageCircle className="size-4" aria-hidden />
          {plan.ctaLabel}
          <ArrowRight className="size-4" aria-hidden />
        </a>
      ) : (
        <p role="alert" className="mt-6 rounded-2xl border border-white/15 p-3 text-center text-xs text-white/60">
          Contato ainda não configurado.
        </p>
      )}
      {plan.lead && <p className="mt-7 text-xs font-extrabold uppercase tracking-wider text-white/50">{plan.lead}</p>}
      <ul className="mt-3 space-y-3">
        {plan.features.map((f) => (
          <li key={f} className="flex items-start gap-3 text-sm font-semibold">
            <Check className="mt-0.5 size-4 shrink-0 text-[rgb(var(--gr))]" aria-hidden />
            {f}
          </li>
        ))}
      </ul>
      {plan.note && <p className="mt-auto pt-6 text-xs text-white/45">{plan.note}</p>}
    </Reveal>
  );
}

/** "sim" vira check, "não"/"-" vira traço; qualquer outro texto aparece como está. */
function Cell({ value }: { value: string }) {
  const v = value.trim().toLowerCase();
  if (v === "sim") return <Check className="mx-auto size-5 text-[rgb(var(--gr))]" aria-label="Incluso" />;
  if (v === "não" || v === "nao" || v === "-" || v === "") return <span className="text-white/25" aria-label="Não incluso">—</span>;
  return <span className="text-xs font-bold">{value}</span>;
}

function ComparisonTable({ comparison, plans }: { comparison: SiteContent["pricing"]["comparison"]; plans: PricingPlan[] }) {
  return (
    <section id="comparativo" className="px-6 pb-24">
      <div className="mx-auto max-w-5xl">
        <Reveal>
          <h2 className="text-center text-[clamp(2rem,4.5vw,3.6rem)] uppercase" style={DISPLAY}>
            {comparison.title}
          </h2>
          {comparison.subtitle && <p className="mt-3 text-center text-white/60">{comparison.subtitle}</p>}
        </Reveal>
        <div className="mt-10 overflow-x-auto rounded-3xl border border-white/10 bg-white/[0.02]">
          <table className="w-full min-w-[640px] border-collapse text-sm">
            <caption className="sr-only">Comparativo de recursos entre os planos</caption>
            <thead>
              <tr>
                <th scope="col" className="px-5 py-5 text-left text-xs font-bold uppercase tracking-wider text-white/45">
                  Recursos
                </th>
                {plans.map((pl) => (
                  <th key={pl.name} scope="col" className={`px-3 py-5 text-center ${pl.highlight ? "bg-[rgb(var(--gr)/0.12)]" : ""}`}>
                    <span className="block text-base uppercase" style={DISPLAY}>
                      {pl.name}
                    </span>
                    <span className="block text-xs font-semibold text-white/55">{/^[\d.,]+$/.test(pl.price) ? `R$ ${pl.price}${pl.period}` : pl.price}</span>
                  </th>
                ))}
              </tr>
            </thead>
            {comparison.groups.map((g) => (
              <tbody key={g.title}>
                <tr>
                  <th colSpan={plans.length + 1} scope="colgroup" className="bg-white/[0.04] px-5 py-3 text-left text-xs font-extrabold uppercase tracking-wider text-[rgb(var(--gr))]">
                    {g.title}
                  </th>
                </tr>
                {g.rows.map((row) => {
                  const [label, ...vals] = row.split("|").map((x) => x.trim());
                  return (
                    <tr key={row} className="border-t border-white/[0.06]">
                      <th scope="row" className="px-5 py-3.5 text-left font-semibold text-white/85">
                        {label}
                      </th>
                      {plans.map((pl, i) => (
                        <td key={pl.name} className={`px-3 py-3.5 text-center ${pl.highlight ? "bg-[rgb(var(--gr)/0.07)]" : ""}`}>
                          <Cell value={vals[i] ?? ""} />
                        </td>
                      ))}
                    </tr>
                  );
                })}
              </tbody>
            ))}
          </table>
        </div>
      </div>
    </section>
  );
}

/** "15" ou "15,90" → número; vazio ou inválido → null (sob consulta). */
function parsePrice(v: string): number | null {
  const n = Number(v.replace(/[^\d,.-]/g, "").replace(/\./g, "").replace(",", "."));
  return /\d/.test(v) && Number.isFinite(n) && n >= 0 ? n : null;
}
const brl = (n: number) => n.toLocaleString("pt-BR", { style: "currency", currency: "BRL" });

function PlanBuilder({
  open,
  builder,
  contact,
  onClose,
}: {
  open: boolean;
  builder: SiteContent["pricing"]["builder"];
  contact: SiteContent["contact"];
  onClose: () => void;
}) {
  const [picked, setPicked] = useState<Set<number>>(new Set());
  const dialog = useRef<HTMLDivElement>(null);
  const closeRef = useRef(onClose);
  useEffect(() => {
    closeRef.current = onClose;
  });

  useEffect(() => {
    if (!open) return;
    const prev = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    dialog.current?.focus();
    const onKey = (e: KeyboardEvent) => e.key === "Escape" && closeRef.current();
    document.addEventListener("keydown", onKey);
    return () => {
      document.body.style.overflow = prev;
      document.removeEventListener("keydown", onKey);
    };
  }, [open]);

  const chosen = builder.modules.filter((_, i) => picked.has(i));
  const prices = chosen.map((m) => parsePrice(m.price));
  const known = prices.length > 0 && prices.every((x) => x !== null);
  const total = known ? (prices as number[]).reduce((a, b) => a + b, 0) : null;
  const totalLabel = total !== null ? `${brl(total)}/mês` : "Valor sob consulta";

  const text =
    "Olá! Quero montar um plano personalizado da ChefGrowth.\n\nMódulos:\n" +
    chosen.map((m) => `- ${m.title}`).join("\n") +
    `\n\nTotal: ${totalLabel}`;
  const href = contact.whatsapp
    ? `https://wa.me/${contact.whatsapp}?text=${encodeURIComponent(text)}`
    : contact.email
      ? `mailto:${contact.email}?subject=${encodeURIComponent("Plano personalizado")}&body=${encodeURIComponent(text)}`
      : "";

  const toggle = (i: number) =>
    setPicked((cur) => {
      const n = new Set(cur);
      if (n.has(i)) n.delete(i);
      else n.add(i);
      return n;
    });

  return (
    <AnimatePresence>
      {open && (
        <motion.div
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          className="fixed inset-0 z-50 grid place-items-center bg-black/70 p-4 backdrop-blur-sm"
          onMouseDown={(e) => e.target === e.currentTarget && onClose()}
        >
          <motion.div
            ref={dialog}
            role="dialog"
            aria-modal="true"
            aria-labelledby="builder-title"
            tabIndex={-1}
            initial={{ y: 24, scale: 0.97 }}
            animate={{ y: 0, scale: 1 }}
            exit={{ y: 24, scale: 0.97 }}
            className="flex max-h-[90vh] w-full max-w-2xl flex-col overflow-hidden rounded-[28px] border border-white/15 bg-[#120D0A] text-[#F5EFE8] shadow-2xl outline-none"
          >
            <div className="flex items-start justify-between gap-4 border-b border-white/10 p-6">
              <div>
                <h2 id="builder-title" className="text-2xl uppercase" style={DISPLAY}>
                  {builder.title}
                </h2>
                <p className="mt-1 text-sm text-white/60">{builder.text}</p>
              </div>
              <button onClick={onClose} aria-label="Fechar" className="grid size-9 shrink-0 place-items-center rounded-full border border-white/15 hover:bg-white/10">
                <X className="size-4" />
              </button>
            </div>

            <ul className="flex-1 space-y-2 overflow-y-auto p-4">
              {builder.modules.map((m, i) => {
                const price = parsePrice(m.price);
                return (
                  <li key={m.title}>
                    <label
                      className={`flex cursor-pointer items-start gap-4 rounded-2xl border p-4 transition ${
                        picked.has(i) ? "border-[rgb(var(--gr))] bg-[rgb(var(--gr)/0.1)]" : "border-white/10 hover:bg-white/[0.04]"
                      }`}
                    >
                      <input type="checkbox" checked={picked.has(i)} onChange={() => toggle(i)} className="mt-1 size-4 accent-[rgb(var(--gr))]" />
                      <span className="flex-1">
                        <span className="block font-extrabold">{m.title}</span>
                        {m.text && <span className="block text-sm text-white/60">{m.text}</span>}
                      </span>
                      <span className="shrink-0 text-sm font-bold text-white/70">{price !== null ? `${brl(price)}/mês` : "sob consulta"}</span>
                    </label>
                  </li>
                );
              })}
            </ul>

            <div className="flex flex-wrap items-center justify-between gap-4 border-t border-white/10 p-6">
              <div aria-live="polite">
                <span className="block text-xs font-bold uppercase tracking-wider text-white/45">Total mensal</span>
                <span className="text-xl font-extrabold">{chosen.length ? totalLabel : "—"}</span>
              </div>
              {!href ? (
                <p role="alert" className="text-sm text-white/60">
                  Contato ainda não configurado.
                </p>
              ) : chosen.length ? (
                <a href={href} className="inline-flex items-center gap-2 rounded-full bg-[rgb(var(--gr))] px-7 py-3.5 text-sm font-extrabold text-black transition hover:scale-[1.03]">
                  <MessageCircle className="size-4" aria-hidden />
                  {builder.sendLabel}
                </a>
              ) : (
                <button disabled className="rounded-full bg-white/10 px-7 py-3.5 text-sm font-extrabold text-white/40">
                  Marque ao menos um módulo
                </button>
              )}
            </div>
          </motion.div>
        </motion.div>
      )}
    </AnimatePresence>
  );
}
