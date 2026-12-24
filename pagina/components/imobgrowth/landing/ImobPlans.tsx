"use client";

import { useState } from "react";
import { motion } from "framer-motion";
import {
  ArrowRight,
  BarChart3,
  Check,
  Globe,
  Info,
  Palette,
  Rocket,
  ShieldCheck,
  Smartphone,
  Sparkles,
  Star,
  Users,
  X,
  type LucideIcon,
} from "lucide-react";
import { Reveal } from "@/components/ui/reveal";
import { whatsappLink } from "./config";
import { Footer, Header, Kicker } from "./shared";
import {
  addonPrice,
  brl,
  planPrice,
  planValue,
  type AddonIcon,
  type BillingCycle,
  type FeatureValue,
  type Plan,
  type PlanCatalog,
} from "./plans";

const ADDON_ICONS: Record<AddonIcon, LucideIcon> = {
  globe: Globe,
  palette: Palette,
  rocket: Rocket,
  sparkles: Sparkles,
  shield: ShieldCheck,
  chart: BarChart3,
  users: Users,
  phone: Smartphone,
};

const CYCLES: { id: BillingCycle; label: string }[] = [
  { id: "monthly", label: "Mensal" },
  { id: "yearly", label: "Anual" },
];

/* ───────────────────────── Hero ───────────────────────── */

function Hero({
  cycle,
  setCycle,
  yearlyDiscount,
  single,
}: {
  single: boolean;
  cycle: BillingCycle;
  setCycle: (c: BillingCycle) => void;
  yearlyDiscount: number;
}) {
  return (
    <section className="relative overflow-hidden pb-16 pt-32 md:pt-40">
      <div aria-hidden className="absolute left-6 top-24 hidden gap-1 md:flex">
        <span className="h-12 w-12 rounded-t-full bg-[#A855F7]/80" />
        <span className="h-12 w-12 rounded-t-full bg-[#A855F7]/60" />
      </div>
      <motion.span
        aria-hidden
        initial={{ opacity: 0, scale: 0.6 }}
        animate={{ opacity: 1, scale: 1 }}
        transition={{ delay: 0.3, duration: 0.7 }}
        className="absolute left-[44%] top-24 hidden h-14 w-14 rounded-lg bg-[#14B8A6]/70 lg:block"
      />
      <motion.span
        aria-hidden
        initial={{ opacity: 0, y: -10 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ delay: 0.45, duration: 0.7 }}
        className="absolute left-[60%] top-28 hidden h-11 w-11 rounded-full bg-[#F43F5E]/80 lg:block"
      />
      <div className="relative mx-auto grid max-w-6xl items-end gap-10 px-5 lg:grid-cols-[1.2fr_1fr]">
        <Reveal>
          <span className="inline-flex items-center gap-2 rounded-full border border-white/15 bg-white/5 px-3 py-1 text-xs text-white/80">
            <span className="rounded-full bg-white/10 px-2 py-0.5 font-mono text-[10px]">{new Date().getFullYear()}</span>
            Planos e preços
            <span className="h-1.5 w-1.5 rounded-full bg-[#4ADE80]" />
          </span>
          <h1 className="mt-6 text-4xl font-extrabold leading-[1.05] tracking-tight text-white md:text-6xl">
            Planos ImobGrowth
            <span className="block font-medium text-white/80">
              {single ? "Um plano só, com app e site." : "Escolha o plano ideal para a sua operação."}
            </span>
          </h1>
        </Reveal>
        {yearlyDiscount > 0 && (
        <Reveal delay={0.1}>
          <div className="rounded-2xl border border-white/10 bg-white/[0.02] p-5 text-white shadow-2xl">
            <div className="flex items-center justify-between">
              <p className="font-mono text-[10px] uppercase tracking-[0.18em] text-white/50">Ciclo de cobrança</p>
              <span className="rounded-full border border-[#4ADE80]/30 bg-[#4ADE80]/10 px-2.5 py-0.5 font-mono text-[10px] uppercase tracking-wider text-[#4ADE80]">
                Economize {Math.round(yearlyDiscount * 100)}% no anual
              </span>
            </div>
            <div className="mt-3 grid grid-cols-2 rounded-full border border-white/10 bg-white/[0.04] p-1" role="radiogroup" aria-label="Ciclo de cobrança">
              {CYCLES.map((c) => (
                <button
                  key={c.id}
                  type="button"
                  role="radio"
                  aria-checked={cycle === c.id}
                  onClick={() => setCycle(c.id)}
                  className={`rounded-full py-2.5 text-sm font-semibold transition-colors ${
                    cycle === c.id ? "bg-white text-[#0B1020]" : "text-white/60 hover:text-white"
                  }`}
                >
                  {c.label}
                </button>
              ))}
            </div>
          </div>
        </Reveal>
        )}
      </div>
    </section>
  );
}

/* ───────────────────────── Cards ───────────────────────── */

function FeatureRow({ label, value }: { label: string; value: FeatureValue }) {
  const included = value !== false;
  return (
    <li className="flex items-start gap-2.5 py-2 text-sm">
      {value === false ? (
        <X className="mt-0.5 h-4 w-4 shrink-0 text-white/30" />
      ) : typeof value === "string" && value.toLowerCase().includes("parte") ? (
        <Info className="mt-0.5 h-4 w-4 shrink-0 text-[#38BDF8]" />
      ) : (
        <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#38BDF8]" />
      )}
      <span className={included ? "text-white/80" : "text-white/35"}>
        {label}
        {typeof value === "string" && <span className="ml-1 text-xs text-white/45">· {value}</span>}
      </span>
    </li>
  );
}

function PlanCard({
  plan,
  cycle,
  index,
  catalog,
}: {
  plan: Plan;
  cycle: BillingCycle;
  index: number;
  catalog: PlanCatalog;
}) {
  const { perMonth, yearlyTotal } = planPrice(plan, cycle, catalog.yearlyDiscount);
  return (
    <div className={`relative flex h-full flex-col p-7 md:p-8 ${plan.popular ? "bg-[#0EA5E9]/10" : "bg-white/[0.02]"}`}>
      {plan.popular && (
        <span className="absolute right-6 top-6 flex items-center gap-1 font-mono text-[10px] uppercase tracking-[0.16em] text-[#38BDF8]">
          <Star className="h-3 w-3 fill-current" /> Mais popular
        </span>
      )}
      <h2 className="text-4xl font-extrabold tracking-tight">{plan.name}</h2>
      <p className="mt-2 text-sm text-white/55">{plan.audience}</p>

      <div className="mt-10 flex items-end gap-1.5">
        <motion.span
          key={`${plan.id}-${cycle}`}
          initial={{ opacity: 0, y: 6 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.25, delay: index * 0.04 }}
          className="text-4xl font-extrabold tracking-tight"
        >
          {brl(perMonth)}
        </motion.span>
        <span className="pb-1.5 text-sm text-white/50">/mês</span>
      </div>
      <p className="mt-2 font-mono text-[11px] uppercase tracking-wider text-white/60">
        {cycle === "yearly" ? "cobrado anualmente" : "cobrado mensalmente"}
      </p>
      <p className="mt-2 min-h-[2.5rem] text-xs leading-relaxed text-white/50">
        {cycle === "yearly"
          ? `Valor equivalente à média mensal do plano anual, totalizando ${brl(yearlyTotal)}.`
          : catalog.yearlyDiscount > 0
            ? "Sem fidelidade. Troque para o anual quando quiser e economize."
            : "Sem fidelidade."}
      </p>
      {plan.setupPrice > 0 ? (
        <p className="mt-3 text-xs text-white/55">Implantação: {brl(plan.setupPrice)}</p>
      ) : plan.setupNote ? (
        <p className="mt-3 text-xs italic text-white/45">{plan.setupNote}</p>
      ) : null}

      <ul className="mt-6 flex-1 border-t border-white/10 pt-4">
        {catalog.rows.map((row) => (
          <FeatureRow key={row.id} label={row.label} value={planValue(plan, row.id)} />
        ))}
      </ul>

      <a
        href={whatsappLink(`Olá! Tenho interesse no plano ${plan.name} (${cycle === "yearly" ? "anual" : "mensal"}) do ImobGrowth.`)}
        target="_blank"
        rel="noopener noreferrer"
        className={`group mt-8 flex items-center justify-center gap-2 rounded-full py-3.5 text-sm font-semibold text-white transition-colors ${
          plan.popular ? "bg-[#0EA5E9] hover:bg-[#38BDF8]" : "border border-white/15 bg-white/5 hover:bg-white/10"
        }`}
      >
        Quero este plano
        <ArrowRight className="h-4 w-4 transition-transform group-hover:translate-x-0.5" />
      </a>
    </div>
  );
}

const GRID_COLS: Record<number, string> = {
  1: "md:grid-cols-1 md:max-w-md md:mx-auto",
  2: "md:grid-cols-2",
  3: "md:grid-cols-3",
  4: "md:grid-cols-2 xl:grid-cols-4",
  5: "md:grid-cols-3 xl:grid-cols-5",
  6: "md:grid-cols-3",
};

function Plans({ cycle, catalog }: { cycle: BillingCycle; catalog: PlanCatalog }) {
  const cols = GRID_COLS[Math.min(catalog.plans.length, 6)] ?? "md:grid-cols-3";
  return (
    <section className="relative mx-auto max-w-6xl px-5 pb-24">
      <Reveal>
        <div className={`grid overflow-hidden rounded-sm border border-white/10 text-white shadow-[0_40px_80px_-30px_rgba(0,0,0,0.8)] md:divide-x md:divide-white/10 ${cols}`}>
          {catalog.plans.map((p, i) => (
            <div key={p.id} className="border-b border-white/10 last:border-b-0 md:border-b-0">
              <PlanCard plan={p} cycle={cycle} index={i} catalog={catalog} />
            </div>
          ))}
        </div>
      </Reveal>
    </section>
  );
}

/* ───────────────────────── Extras ───────────────────────── */

function Extras({ catalog }: { catalog: PlanCatalog }) {
  const extras = catalog.addons;
  if (!extras.length) return null;
  return (
    <section className="border-t border-white/10">
      <div className="mx-auto max-w-6xl px-5 py-24">
        <div className="grid gap-8 lg:grid-cols-[1.2fr_1fr] lg:items-end">
          <Reveal>
            <Kicker>Adicionais</Kicker>
            <h2 className="mt-5 text-4xl font-extrabold leading-[1.05] tracking-tight text-white md:text-5xl">
              Potencialize seu plano com adicionais
            </h2>
          </Reveal>
          <Reveal delay={0.1}>
            <p className="text-base leading-relaxed text-white/60">
              Adicione o que sua operação precisa quando precisar, sem trocar de plataforma.
            </p>
          </Reveal>
        </div>
        <Reveal delay={0.1}>
          <div className="mt-12 grid border border-white/10 md:grid-cols-3 md:divide-x md:divide-white/10">
            {extras.map((e) => {
              const Icon = ADDON_ICONS[e.icon] ?? Sparkles;
              return (
                <a
                  key={e.id}
                  href={e.href ?? whatsappLink(`Olá! Quero saber mais sobre: ${e.label}.`)}
                  {...(e.href ? {} : { target: "_blank", rel: "noopener noreferrer" })}
                  className="group block border-b border-white/10 bg-white/[0.02] p-6 transition-colors last:border-b-0 hover:bg-white/[0.05] md:border-b-0"
                >
                  <span className="grid h-8 w-8 place-items-center rounded-md bg-[#0EA5E9]/15 text-[#38BDF8]">
                    <Icon className="h-4 w-4" />
                  </span>
                  <p className="mt-6 font-bold text-white">{e.label}</p>
                  {e.description && <p className="mt-1.5 text-sm text-white/55">{e.description}</p>}
                  <p className="mt-3 font-mono text-[11px] uppercase tracking-wider text-[#38BDF8]">{addonPrice(e)}</p>
                </a>
              );
            })}
          </div>
        </Reveal>
      </div>
    </section>
  );
}

function Checklist({ single }: { single: boolean }) {
  return (
    <section className="border-t border-white/10">
      <div className="mx-auto max-w-6xl px-5 py-24">
        <Reveal>
          <h2 className="text-3xl font-extrabold tracking-tight text-white md:text-4xl">O que conferir antes de contratar?</h2>
          <div className="mt-5 max-w-2xl space-y-3 text-white/65">
            <p>
              Compare o mesmo ciclo de cobrança: valor mensal equivalente, total do período, implantação e o que
              está incluído.
            </p>
            <p>
              {single
                ? "Veja na lista do plano o que já vem incluído. O que aparece em Adicionais é contratado à parte."
                : "Veja se você precisa de domínio próprio e de app com a sua marca agora ou mais adiante: os dois podem ser adicionados depois, sem migrar seus imóveis."}
            </p>
            <p>A proposta comercial registra o plano, os adicionais e cada cobrança aplicável.</p>
          </div>
          <p className="mt-6 text-sm font-semibold text-white">
            {/* eslint-disable-next-line @next/next/no-html-link-for-pages -- rota proxy da Vercel, não da `pagina` */}
            <a href="/produtos/sites" className="hover:text-[#38BDF8]">
              Conhecer o ImobGrowth Sites
            </a>
            <span className="mx-2 text-white/30">·</span>
            {/* eslint-disable-next-line @next/next/no-html-link-for-pages -- rota proxy da Vercel, não da `pagina` */}
            <a href="/produtos/app" className="hover:text-[#38BDF8]">
              Conhecer o ImobGrowth App
            </a>
          </p>
        </Reveal>
      </div>
    </section>
  );
}

function LinksBar() {
  const links = [
    { href: "/produtos/sites", label: "ImobGrowth Sites" },
    { href: "/produtos/app", label: "ImobGrowth App" },
    { href: "/produtos", label: "Todos os produtos" },
    { href: whatsappLink("Olá! Quero falar com um especialista ImobGrowth."), label: "Falar com especialista" },
  ];
  return (
    <nav className="border-t border-white/10" aria-label="Links rápidos">
      <div className="mx-auto flex max-w-6xl flex-wrap items-center justify-center gap-x-5 gap-y-2 px-5 py-10 text-xs text-white/60">
        {links.map((l, i) => (
          <span key={l.label} className="flex items-center gap-5">
            {i > 0 && <span className="h-3 w-px bg-white/20" />}
            <a
              href={l.href}
              {...(l.href.startsWith("http") ? { target: "_blank", rel: "noopener noreferrer" } : {})}
              className="hover:text-white"
            >
              {l.label}
            </a>
          </span>
        ))}
      </div>
    </nav>
  );
}

/** Sem catálogo publicado não há preço para mostrar. */
function NoPlans() {
  return (
    <section className="mx-auto max-w-3xl px-5 pb-24 pt-40 text-center">
      <h1 className="text-4xl font-extrabold tracking-tight text-white md:text-5xl">Planos ImobGrowth</h1>
      <p className="mt-4 text-lg text-white/60">Fale com a gente para saber os valores e o que está incluído.</p>
      <a
        href={whatsappLink("Olá! Quero saber os planos e valores do ImobGrowth.")}
        target="_blank"
        rel="noopener noreferrer"
        className="mt-8 inline-flex items-center gap-2 rounded-full bg-[#0EA5E9] px-6 py-3.5 text-sm font-semibold text-white hover:bg-[#38BDF8]"
      >
        Consultar valores
        <ArrowRight className="h-4 w-4" />
      </a>
    </section>
  );
}

export function ImobPlans({ catalog }: { catalog: PlanCatalog | null }) {
  const [selected, setCycle] = useState<BillingCycle>("yearly");
  // Sem desconto anual não há o que escolher: o preço é o mensal.
  const cycle: BillingCycle = catalog && catalog.yearlyDiscount > 0 ? selected : "monthly";
  return (
    <div className="min-h-screen overflow-x-clip bg-[radial-gradient(ellipse_at_top_left,#3B1230_0%,transparent_45%),radial-gradient(ellipse_at_top_right,#0E1E3D_0%,transparent_50%)] bg-[#0B0B14] font-[family-name:var(--font-plus-jakarta-sans)] text-white antialiased selection:bg-[#0EA5E9]/40">
      <Header />
      <main>
        {catalog ? (
          <>
            <Hero cycle={cycle} setCycle={setCycle} yearlyDiscount={catalog.yearlyDiscount} single={catalog.plans.length === 1} />
            <Plans cycle={cycle} catalog={catalog} />
            <Extras catalog={catalog} />
            <Checklist single={catalog.plans.length === 1} />
          </>
        ) : (
          <NoPlans />
        )}
        <LinksBar />
      </main>
      <Footer />
    </div>
  );
}
