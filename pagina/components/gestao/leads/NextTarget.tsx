"use client";

// Destaque da tela: a próxima jogada e o ritmo do dia.
import { AnimatePresence, motion } from "motion/react";
import { Crosshair, Dices, MessageCircle, SkipForward } from "lucide-react";
import { useState, type ReactNode } from "react";
import { Btn, Card, Pill, Select, inputClass } from "@/components/imobgrowth/app/ui";
import { DAILY_TARGET, TIER_COLOR } from "../maps/lead";
import type { Lead } from "./rules";
import type { Outreach } from "./useOutreach";
import type { Sweep } from "./useSweep";
import { P } from "@/lib/gestao/product";

const PRODUCTS = { lotes: "lotes", casas: "casas", "imóveis": "imóveis" };

export function Ring({ value, max, color, size, children }: { value: number; max: number; color: string; size: number; children: ReactNode }) {
  const length = 2 * Math.PI * 44;
  return (
    <span className="relative inline-flex shrink-0 items-center justify-center" style={{ width: size, height: size }}>
      <svg viewBox="0 0 100 100" className="absolute inset-0 -rotate-90" aria-hidden>
        <circle cx="50" cy="50" r="44" fill="none" stroke="currentColor" strokeOpacity="0.1" strokeWidth="8" />
        <circle cx="50" cy="50" r="44" fill="none" stroke={color} strokeWidth="8" strokeLinecap="round" className="transition-all duration-700 motion-reduce:transition-none"
          strokeDasharray={length} strokeDashoffset={length * (1 - Math.min(value / max, 1))} />
      </svg>
      {children}
    </span>
  );
}

export function NextTarget({ target, waiting, outreach, sweep, onSkip, onShuffle, onOpen }: {
  target?: Lead; waiting: number; outreach: Outreach; sweep: Sweep; onSkip: () => void; onShuffle: () => void; onOpen: (id: string) => void;
}) {
  const [editing, setEditing] = useState(false);
  const { approachedToday, template, setTemplate, product, setProduct, message, link, contact } = outreach;
  const url = target && link(target);
  const left = Math.max(0, DAILY_TARGET - approachedToday);

  return (
    <div className="grid gap-4 lg:grid-cols-[minmax(0,1fr)_17rem]">
      <Card className="relative overflow-hidden border-primary/40 bg-gradient-to-br from-primary/20 via-card to-card p-5 md:p-6">
        <div aria-hidden className="pointer-events-none absolute -right-24 -top-24 size-72 rounded-full bg-primary/20 blur-3xl" />
        <div className="relative space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <span className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.2em] text-primary">
              <Crosshair className="size-4" /> Próximo alvo
            </span>
            <span className="text-xs text-muted-foreground">{waiting} na mira</span>
          </div>

          {!target ? (
            <div className="space-y-3 py-6">
              <p className="text-xl font-bold">Território limpo.</p>
              <p className="text-sm text-muted-foreground">Nenhum lead novo com celular esperando. Hora de varrer o mapa atrás de mais.</p>
              <Btn loading={sweep.sweeping} disabled={!sweep.ready} onClick={sweep.sweep}>Varrer território</Btn>
            </div>
          ) : (
            <AnimatePresence mode="wait" initial={false}>
              <motion.div key={target.id} initial={{ opacity: 0, x: 24 }} animate={{ opacity: 1, x: 0 }} exit={{ opacity: 0, x: -24 }}
                transition={{ duration: 0.18 }} className="space-y-4">
                <div className="flex items-center gap-4">
                  <Ring value={target.score} max={100} color={TIER_COLOR[target.tier]} size={84}>
                    <span className="text-center leading-none">
                      <span className="block text-2xl font-black tabular-nums">{target.score}</span>
                      <span className="text-[10px] uppercase text-muted-foreground">{target.tier}</span>
                    </span>
                  </Ring>
                  <div className="min-w-0 space-y-1.5">
                    <button type="button" onClick={() => onOpen(target.id)} className="cursor-pointer text-left text-2xl font-black leading-tight tracking-tight hover:text-primary md:text-3xl">
                      {target.name}
                    </button>
                    <p className="text-sm text-muted-foreground">{[target.phone || target.whatsapp, target.city, target.niche].filter(Boolean).join(" · ")}</p>
                    <div className="flex flex-wrap gap-1.5">
                      {target.reasons.map((r) => <Pill key={r} color={TIER_COLOR[target.tier]}>{r}</Pill>)}
                    </div>
                  </div>
                </div>

                <div className="rounded-2xl rounded-tl-sm border border-emerald-500/30 bg-emerald-500/10 p-3 text-sm">{message(target)}</div>

                <div className="flex flex-wrap items-center gap-2">
                  {url && (
                    <a href={url} target="_blank" rel="noopener noreferrer" onClick={() => contact(target)}
                      className="inline-flex items-center gap-2 rounded-xl bg-emerald-600 px-6 py-3 text-base font-bold text-white shadow-lg shadow-emerald-600/30 transition hover:bg-emerald-500">
                      <MessageCircle className="size-5" /> Abordar agora
                    </a>
                  )}
                  <Btn variant="ghost" onClick={onSkip} disabled={waiting < 2}><SkipForward className="size-4" /> Pular</Btn>
                  <Btn variant="ghost" onClick={onShuffle} disabled={waiting < 2}><Dices className="size-4" /> Sortear</Btn>
                  <button type="button" onClick={() => setEditing(!editing)} aria-expanded={editing} className="ml-auto cursor-pointer text-xs text-primary hover:underline">
                    {editing ? "Fechar mensagem" : "Editar mensagem"}
                  </button>
                </div>
              </motion.div>
            </AnimatePresence>
          )}

          {editing && target && (
            <div className="space-y-2 border-t border-border pt-3">
              <textarea className={inputClass} rows={3} aria-label="Mensagem de abordagem" value={template} onChange={(e) => setTemplate(e.target.value)} />
              <div className="flex flex-wrap items-center justify-between gap-2 text-xs text-muted-foreground">
                <span>{P.id === "imobgrowth" ? "[nome] e [lotes/casas] são preenchidos" : "[nome] é preenchido"} em cada envio. A edição vale só agora.</span>
                {P.id === "imobgrowth" && <Select aria-label="O que a empresa vende" className="w-auto" options={PRODUCTS} value={product} onChange={(e) => setProduct(e.target.value)} />}
              </div>
            </div>
          )}
        </div>
      </Card>

      <Card className="flex flex-col items-center justify-center gap-3 text-center">
        <span className="text-xs font-bold uppercase tracking-[0.2em] text-muted-foreground">Ritmo de hoje</span>
        <Ring value={approachedToday} max={DAILY_TARGET} color="#10B981" size={148}>
          <span>
            <span className="block text-4xl font-black tabular-nums">{approachedToday}</span>
            <span className="text-xs text-muted-foreground">de {DAILY_TARGET}</span>
          </span>
        </Ring>
        <p className="text-sm font-semibold">
          {!left ? "Meta do dia batida." : !approachedToday ? "Mande a primeira agora." : `Faltam ${left} abordagens.`}
        </p>
      </Card>
    </div>
  );
}
