"use client";

// Cabeçalho de comando e o Alvo (TAM, SAM e SOM).
import { motion } from "motion/react";
import { useState, type ReactNode } from "react";
import { Card, Pill } from "@/components/imobgrowth/app/ui";
import { list, obj, str, texts, type Obj } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { LEVELS, STAT, editItem, editSize, editSummary, freshness, intel, share, type OnEdit } from "./model";
import { Act, AddButton, EditButton, Kicker } from "./parts";

export function CommandHeader({ map, onEdit, actions }: { map: Obj; onEdit: OnEdit; actions: ReactNode }) {
  const blocks = intel(map);
  const done = blocks.filter((b) => b.done).length;
  const fresh = freshness(map.atualizado_em);
  const thesis = str(map.tese_uma_linha);
  return (
    <Card className="relative overflow-hidden border-primary/30 bg-linear-to-br from-primary/20 via-card to-card p-5 md:p-8">
      <div aria-hidden className="pointer-events-none absolute -top-32 -right-20 size-96 rounded-full bg-primary/25 blur-3xl" />
      <div className="relative space-y-6">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex flex-wrap items-center gap-2">
            <Kicker className="text-primary">Sala de guerra</Kicker>
            {fresh && <Pill color={fresh.stale ? "#F59E0B" : "#10B981"}>{fresh.stale ? "Revisar: mapa de" : "Atualizado em"} {fresh.date}</Pill>}
          </div>
          <div className="flex flex-wrap gap-2">{actions}</div>
        </div>

        <div className="flex items-start gap-2">
          <p className={cn("max-w-4xl text-2xl font-black leading-tight tracking-tight text-balance md:text-4xl", !thesis && "text-muted-foreground")}>
            {thesis || "A tese do mercado ainda não foi escrita."}
          </p>
          <EditButton label="Editar resumo" onClick={() => onEdit(editSummary(map))} />
        </div>

        <div className="space-y-2">
          <div className="flex items-baseline justify-between gap-3 text-xs">
            <span className="font-semibold text-muted-foreground">Inteligência mapeada</span>
            <span className="font-black tabular-nums">{done} de {blocks.length}</span>
          </div>
          <div className="flex gap-1">
            {blocks.map((b, i) => (
              <motion.span key={b.label} aria-hidden initial={{ opacity: 0 }} animate={{ opacity: 1 }} transition={{ delay: i * 0.05 }}
                className={cn("h-2 flex-1 rounded-full", b.done ? "bg-primary shadow-[0_0_8px] shadow-primary/60" : "bg-muted")} />
            ))}
          </div>
          {done < blocks.length && (
            <div className="flex flex-wrap items-center gap-2 pt-1">
              <span className="text-xs text-muted-foreground">Pontos cegos:</span>
              {blocks.filter((b) => !b.done).map((b) => <AddButton key={b.label} label={b.label} onClick={() => onEdit(b.edit)} />)}
            </div>
          )}
        </div>
      </div>
    </Card>
  );
}

const RINGS = ["inset-0", "inset-[18%]", "inset-[35%]"];

export function Target({ map, onEdit }: { map: Obj; onEdit: OnEdit }) {
  const [selected, setSelected] = useState(2);
  const sizes = obj(map.tamanho);
  const values = LEVELS.map((l) => str(obj(sizes[l.key]).valor));
  const level = LEVELS[selected];
  return (
    <Act id="alvo" step={1} title="O alvo" question="Quanto vale este mercado e que fatia vamos buscar?">
      <Card className="grid items-center gap-6 p-5 md:grid-cols-[minmax(0,20rem)_1fr] md:p-7">
        <div className="relative mx-auto aspect-square w-full max-w-xs">
          {LEVELS.map((l, i) => (
            <button key={l.key} type="button" onClick={() => setSelected(i)} aria-pressed={selected === i}
              aria-label={`${l.name}: ${values[i] || "sem valor"}`}
              className={cn("absolute cursor-pointer rounded-full border transition", RINGS[i], selected === i && "border-2")}
              style={{ borderColor: l.color, backgroundColor: `${l.color}${selected === i ? "33" : "14"}` }}>
              <span className={cn("absolute left-1/2 -translate-x-1/2 text-xs font-black tracking-widest", i === 2 ? "top-1/2 -translate-y-1/2 text-base" : "top-2")}
                style={{ color: l.color }}>
                {l.name}
              </span>
            </button>
          ))}
          <motion.div aria-hidden className="pointer-events-none absolute inset-0 rounded-full"
            style={{ background: `conic-gradient(from 0deg, transparent 0 78%, ${LEVELS[2].color}55 100%)` }}
            animate={{ rotate: 360 }} transition={{ duration: 6, repeat: Infinity, ease: "linear" }} />
          <motion.span aria-hidden className="pointer-events-none absolute inset-[35%] rounded-full border-2" style={{ borderColor: LEVELS[2].color }}
            animate={{ scale: [1, 1.35], opacity: [0.7, 0] }} transition={{ duration: 2.4, repeat: Infinity }} />
        </div>

        <div className="space-y-3">
          {LEVELS.map((l, i) => {
            const pct = i ? share(values[i], values[i - 1]) : "";
            return (
              <button key={l.key} type="button" onClick={() => setSelected(i)} aria-pressed={selected === i}
                className={cn("block w-full cursor-pointer rounded-xl border-l-4 px-4 py-2 text-left transition hover:bg-muted/60", selected === i && "bg-muted")}
                style={{ borderColor: l.color }}>
                <span className="flex flex-wrap items-center gap-2">
                  <Kicker>{l.name} · {l.label}</Kicker>
                  {pct && <Pill color={l.color}>{pct} do {LEVELS[i - 1].name}</Pill>}
                </span>
                <span className="block text-2xl font-black tracking-tight tabular-nums md:text-3xl">{values[i] || "—"}</span>
              </button>
            );
          })}
          <div className="flex items-start gap-2 rounded-xl border border-dashed border-border p-3">
            <div className="min-w-0 flex-1">
              <Kicker>Como chegamos no {level.name}</Kicker>
              <p className="mt-1 whitespace-pre-wrap text-sm">{str(obj(sizes[level.key]).conta) || "Conta ainda não registrada."}</p>
            </div>
            <EditButton label={`Editar ${level.name}`} onClick={() => onEdit(editSize(map, level.key))} />
          </div>
        </div>
      </Card>

      <Numbers map={map} onEdit={onEdit} />
      <Briefing map={map} onEdit={onEdit} />
    </Act>
  );
}

function Numbers({ map, onEdit }: { map: Obj; onEdit: OnEdit }) {
  const stats = list(map.contexto_setor);
  return (
    <div className="space-y-2">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <Kicker>Números do terreno</Kicker>
        <AddButton label="Número" onClick={() => onEdit(editItem(map, "contexto_setor", "Números do terreno", STAT))} />
      </div>
      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
        {stats.map((s, i) => (
          <motion.button key={i} type="button" onClick={() => onEdit(editItem(map, "contexto_setor", "Números do terreno", STAT, i))}
            initial={{ opacity: 0, y: 10 }} whileInView={{ opacity: 1, y: 0 }} viewport={{ once: true }}
            className="cursor-pointer rounded-2xl border border-border bg-card p-4 text-left hover:border-primary/50">
            <span className="block text-3xl font-black tracking-tight break-words text-primary">{str(s.valor) || "—"}</span>
            <span className="mt-1 block text-sm font-semibold">{str(s.rotulo)}</span>
            <span className="mt-2 flex flex-wrap items-center gap-2 text-xs text-muted-foreground">
              {[str(s.fonte), str(s.ano)].filter(Boolean).join(" · ")}
              {/estimativa/i.test(str(s.fonte)) && <Pill color="#F59E0B">a confirmar</Pill>}
            </span>
          </motion.button>
        ))}
      </div>
    </div>
  );
}

const TABS = [["resumo", "Panorama"], ["tendencias", "Tendências"], ["regulacao", "Regulação"]] as const;

function Briefing({ map, onEdit }: { map: Obj; onEdit: OnEdit }) {
  const [tab, setTab] = useState<(typeof TABS)[number][0]>("resumo");
  const items = tab === "resumo" ? [] : texts(map[tab]);
  const empty = tab === "resumo" ? !str(map.resumo) : !items.length;
  return (
    <Card className="space-y-4">
      <div className="flex flex-wrap items-center gap-1">
        {TABS.map(([key, title]) => (
          <button key={key} type="button" onClick={() => setTab(key)} aria-pressed={tab === key}
            className={cn("cursor-pointer rounded-full px-3 py-1.5 text-xs font-bold", tab === key ? "bg-primary text-primary-foreground" : "text-muted-foreground hover:bg-muted")}>
            {title}
          </button>
        ))}
        <EditButton label="Editar resumo" className="ml-auto" onClick={() => onEdit(editSummary(map))} />
      </div>
      {empty && <p className="text-sm text-muted-foreground">Nada preenchido.</p>}
      {tab === "resumo" ? (
        !empty && <p className="max-w-4xl whitespace-pre-wrap text-sm leading-relaxed">{str(map.resumo)}</p>
      ) : (
        <ul className="grid gap-2 md:grid-cols-2">
          {items.map((t, i) => (
            <li key={i} className="flex gap-3 rounded-xl bg-muted/50 p-3 text-sm">
              <span className="font-black tabular-nums text-primary">{i + 1}</span>
              <span>{t}</span>
            </li>
          ))}
        </ul>
      )}
    </Card>
  );
}
