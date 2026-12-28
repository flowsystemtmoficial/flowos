"use client";

// A Bandeira: a promessa, o radar das frentes, a patente, a próxima jogada e o modo manifesto.
import { ArrowRight, Flag, Maximize2, ShieldCheck, Tag, X, Zap } from "lucide-react";
import { motion } from "motion/react";
import Link from "next/link";
import { useEffect, useState, type ReactNode } from "react";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { P } from "@/lib/gestao/product";
import { rank, type Front, type Gap } from "./model";

export function Hero({ promise, price, guarantee, logo, fronts, value, next, manifesto, tools }: {
  promise: string; price: string; guarantee: string; logo: string; fronts: Front[]; value: number; next?: Gap; manifesto: string; tools: ReactNode;
}) {
  const [open, setOpen] = useState(false);
  return (
    <Card className="relative overflow-hidden p-6 md:p-10">
      <div aria-hidden className="pointer-events-none absolute inset-0 bg-[radial-gradient(80%_100%_at_15%_0%,color-mix(in_srgb,var(--primary)_30%,transparent),transparent_70%)]" />
      <div aria-hidden className="pointer-events-none absolute inset-0 opacity-40 [background-image:linear-gradient(var(--border)_1px,transparent_1px),linear-gradient(90deg,var(--border)_1px,transparent_1px)] [background-size:44px_44px] [mask-image:radial-gradient(70%_70%_at_75%_40%,black,transparent)]" />
      <div aria-hidden className="pointer-events-none absolute inset-x-0 top-0 h-1 bg-primary shadow-[0_0_24px_var(--primary)]" />

      <div className="relative grid items-center gap-8 lg:grid-cols-[1fr_20rem]">
        <div className="space-y-5">
          <p className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.3em] text-primary">
            <Flag aria-hidden className="size-4" /> Nossa bandeira
          </p>
          <motion.h2 initial={{ opacity: 0, y: 16 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.6 }}
            className="text-balance text-3xl font-black leading-[1.05] tracking-tight md:text-5xl">
            {promise || <span className="text-muted-foreground">A promessa ainda não foi escrita.</span>}
          </motion.h2>

          <div className="flex flex-wrap gap-2 text-sm font-bold">
            <span className="flex items-center gap-2 rounded-full bg-primary px-4 py-2 text-primary-foreground">
              <Tag aria-hidden className="size-4" /> {price || "Preço a definir"}
            </span>
            <span className={guarantee ? "flex items-center gap-2 rounded-full border border-emerald-500/60 px-4 py-2 text-emerald-500" : "flex items-center gap-2 rounded-full border border-dashed border-border px-4 py-2 text-muted-foreground"}>
              <ShieldCheck aria-hidden className="size-4" /> {guarantee ? "Com garantia" : "Sem garantia"}
            </span>
          </div>

          {next && (
            <Link href={next.href} className="group flex max-w-xl items-center gap-3 rounded-2xl border border-primary/40 bg-primary/10 p-4 transition hover:border-primary">
              <Zap aria-hidden className="size-6 shrink-0 text-primary" />
              <span className="min-w-0 flex-1">
                <span className="block text-[11px] font-black uppercase tracking-[0.2em] text-muted-foreground">Próxima jogada · {next.front}</span>
                <span className="block font-bold">{next.label}</span>
              </span>
              <ArrowRight aria-hidden className="size-5 shrink-0 text-primary transition group-hover:translate-x-1" />
            </Link>
          )}

          <div className="flex flex-wrap gap-2">
            <Btn onClick={() => setOpen(true)}><Maximize2 className="size-4" /> Modo manifesto</Btn>
            {tools}
          </div>
        </div>

        <div className="text-center">
          <Radar fronts={fronts} />
          <p className="text-5xl font-black tabular-nums">{value}<span className="text-2xl text-primary">%</span></p>
          <p className="text-[11px] font-black uppercase tracking-[0.25em] text-muted-foreground">Força da posição</p>
          <p className="mt-2 inline-block rounded-full border border-primary/50 bg-primary/10 px-4 py-1 text-sm font-black text-primary">{rank(value)}</p>
        </div>
      </div>

      {open && <Manifesto promise={promise} text={manifesto} logo={logo} onClose={() => setOpen(false)} />}
    </Card>
  );
}

const CX = 160, CY = 125, R = 82;

const point = (i: number, total: number, radius: number) => {
  const angle = (i / total) * Math.PI * 2 - Math.PI / 2;
  return [CX + Math.cos(angle) * radius, CY + Math.sin(angle) * radius] as const;
};

const polygon = (radii: number[]) => radii.map((r, i) => point(i, radii.length, r).map((n) => n.toFixed(1)).join(",")).join(" ");

function Radar({ fronts }: { fronts: Front[] }) {
  const shape = polygon(fronts.map((f) => (R * Math.max(f.percent, 4)) / 100));
  return (
    <svg viewBox="0 0 320 240" role="img" aria-label={fronts.map((f) => `${f.name} ${f.percent}%`).join(", ")} className="mx-auto w-full max-w-sm">
      {[0.25, 0.5, 0.75, 1].map((s) => (
        <polygon key={s} points={polygon(fronts.map(() => R * s))} fill="none" stroke="var(--border)" />
      ))}
      {fronts.map((f, i) => {
        const [x, y] = point(i, fronts.length, R);
        return <line key={f.key} x1={CX} y1={CY} x2={x} y2={y} stroke="var(--border)" />;
      })}
      <motion.polygon initial={{ points: polygon(fronts.map(() => 0)) }} animate={{ points: shape }} transition={{ duration: 0.9, ease: "easeOut" }}
        fill="var(--primary)" fillOpacity={0.25} stroke="var(--primary)" strokeWidth={2.5} strokeLinejoin="round" />
      {fronts.map((f, i) => {
        const [x, y] = point(i, fronts.length, (R * Math.max(f.percent, 4)) / 100);
        const [lx, ly] = point(i, fronts.length, R + 18);
        const anchor = Math.abs(lx - CX) < 5 ? "middle" : lx > CX ? "start" : "end";
        return (
          <g key={f.key}>
            <circle cx={x} cy={y} r={3.5} fill="var(--primary)" />
            <text x={lx} y={ly} textAnchor={anchor} className="fill-current text-[11px] font-black uppercase">{f.name}</text>
            <text x={lx} y={ly + 12} textAnchor={anchor} fill="var(--muted-foreground)" className="text-[10px] font-bold">{f.percent}%</text>
          </g>
        );
      })}
    </svg>
  );
}

/** Tela cheia para mostrar em reunião. Esc fecha. */
function Manifesto({ promise, text, logo, onClose }: { promise: string; text: string; logo: string; onClose: () => void }) {
  useEffect(() => {
    const esc = (e: KeyboardEvent) => e.key === "Escape" && onClose();
    window.addEventListener("keydown", esc);
    return () => window.removeEventListener("keydown", esc);
  }, [onClose]);
  return (
    <motion.div role="dialog" aria-modal="true" aria-label="Modo manifesto" initial={{ opacity: 0 }} animate={{ opacity: 1 }}
      className="fixed inset-0 z-[100] overflow-y-auto bg-background text-foreground">
      <div aria-hidden className="pointer-events-none fixed inset-0 bg-[radial-gradient(60%_60%_at_50%_30%,color-mix(in_srgb,var(--primary)_35%,transparent),transparent_70%)]" />
      <button type="button" autoFocus onClick={onClose} aria-label="Fechar" className="fixed right-4 top-4 z-10 cursor-pointer rounded-full border border-border p-2 hover:bg-muted">
        <X className="size-5" />
      </button>
      <div className="relative mx-auto flex min-h-full max-w-5xl flex-col items-center justify-center gap-10 p-8 text-center">
        {logo
          // eslint-disable-next-line @next/next/no-img-element
          ? <img src={logo} alt={`Logo ${P.name}`} className="size-20 object-contain" />
          : <p className="text-sm font-black uppercase tracking-[0.4em] text-primary">{P.name}</p>}
        <motion.p initial={{ opacity: 0, y: 30 }} animate={{ opacity: 1, y: 0 }} transition={{ delay: 0.2, duration: 0.8 }}
          className="text-balance text-4xl font-black leading-[1.05] tracking-tight md:text-7xl">
          {promise || "A promessa ainda não foi escrita."}
        </motion.p>
        <motion.p initial={{ opacity: 0 }} animate={{ opacity: 1 }} transition={{ delay: 0.9, duration: 0.8 }}
          className="max-w-3xl text-balance text-lg text-muted-foreground md:text-2xl">
          {text}
        </motion.p>
      </div>
    </motion.div>
  );
}
