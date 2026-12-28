"use client";

// Manual de Campo: a jornada do cliente em 4 estações, com busca e edição item a item.
import { BookOpenText, LifeBuoy, Rocket, Search, Shield, Target, type LucideIcon } from "lucide-react";
import { MotionConfig, motion } from "motion/react";
import { useEffect, useState, type ReactNode } from "react";
import { Btn, Card, inputClass } from "@/components/imobgrowth/app/ui";
import type { Obj } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { AddButton, Kicker } from "../market/parts";
import { FieldsModal, useSave } from "../mapping-parts";
import { Legal } from "./Legal";
import { MANUALS, joinLine, needsReview, parseLines, plain, isSituation, validated, writeLine, type Line, type ManualKey } from "./model";
import { Onboarding } from "./Onboarding";
import { itemId } from "./parts";
import { Sales } from "./Sales";
import { Support } from "./Support";

type Station = { verb: string; icon: LucideIcon; text: string; active: string; count: (lines: Line[]) => string };

const many = (n: number, one: string, other: string) => `${n} ${n === 1 ? one : other}`;

const STATIONS: Record<ManualKey, Station> = {
  sales_script: {
    verb: "Vender", icon: Target, text: "text-primary", active: "border-primary bg-primary/15 shadow-primary/30",
    count: (l) => many(l.length, "passo", "passos"),
  },
  onboarding_plan: {
    verb: "Implantar", icon: Rocket, text: "text-sky-500", active: "border-sky-500 bg-sky-500/15 shadow-sky-500/30",
    count: (l) => many(l.length, "etapa", "etapas"),
  },
  support_manual: {
    verb: "Sustentar", icon: LifeBuoy, text: "text-emerald-500", active: "border-emerald-500 bg-emerald-500/15 shadow-emerald-500/30",
    count: (l) => many(l.filter(isSituation).length, "situação", "situações"),
  },
  legal_checklist: {
    verb: "Proteger", icon: Shield, text: "text-violet-500", active: "border-violet-500 bg-violet-500/15 shadow-violet-500/30",
    count: (l) => (l.some(needsReview) ? `${l.filter(needsReview).length} a validar` : many(l.length, "regra", "regras")),
  },
};

export function ManualsRoom({ texts, onSave, actions }: {
  texts: Record<ManualKey, string>;
  /** Grava o que mudou no registro dos manuais. */
  onSave: (patch: Obj) => Promise<unknown>;
  actions: ReactNode;
}) {
  const { busy, save } = useSave();
  const [tab, setTab] = useState<ManualKey>("sales_script");
  const [focus, setFocus] = useState<{ index: number; seq: number } | null>(null);
  const [term, setTerm] = useState("");
  const [editing, setEditing] = useState<{ key: ManualKey; line: Line | null } | null>(null);
  const [asText, setAsText] = useState(false);

  const parsed = Object.fromEntries(MANUALS.map(([k]) => [k, parseLines(texts[k])])) as Record<ManualKey, Line[]>;
  const lines = parsed[tab];
  const [, title, hint] = MANUALS.find(([k]) => k === tab)!;
  const filled = MANUALS.filter(([k]) => parsed[k].length).length;
  const wanted = plain(term.trim());
  const results = wanted.length < 2 ? [] : MANUALS.flatMap(([k]) => parsed[k].filter((l) => plain(l.raw).includes(wanted)).map((l) => ({ key: k, line: l }))).slice(0, 12);

  useEffect(() => {
    if (focus) document.getElementById(itemId(focus.index))?.scrollIntoView({ behavior: "smooth", block: "center" });
  }, [focus]);

  const put = (key: ManualKey, text: string) => save(() => onSave({ [key]: text }));
  const open = (key: ManualKey) => { setTab(key); setFocus(null); };
  const jump = (key: ManualKey, index: number) => {
    setTab(key);
    setFocus((f) => ({ index, seq: (f?.seq ?? 0) + 1 }));
    setTerm("");
  };
  const edit = (line: Line | null) => setEditing({ key: tab, line });

  const tool = { lines, focus: focus?.index ?? null, onEdit: edit };
  const toolKey = `${tab}-${focus?.seq ?? 0}`;

  return (
    <MotionConfig reducedMotion="user">
      <Card className="relative overflow-hidden border-primary/30 bg-linear-to-br from-primary/15 via-card to-card p-5 md:p-7">
        <motion.div aria-hidden className="pointer-events-none absolute -top-32 -right-16 size-80 rounded-full bg-primary/20 blur-3xl"
          animate={{ opacity: [0.4, 0.9, 0.4] }} transition={{ duration: 5, repeat: Infinity }} />
        <div className="relative space-y-5">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <Kicker className="flex items-center gap-1.5 text-primary"><BookOpenText className="size-3.5" /> Manual de Campo</Kicker>
            <div className="flex flex-wrap gap-2">{actions}</div>
          </div>
          <div className="space-y-1">
            <p className="text-3xl font-black leading-tight tracking-tighter md:text-5xl">Da primeira conversa ao contrato protegido.</p>
            <p className="text-sm text-muted-foreground">{filled} de {MANUALS.length} manuais escritos. Escolha a estação ou procure o que precisa agora.</p>
          </div>

          <div className="relative">
            <label className="relative block">
              <Search aria-hidden className="absolute top-2.5 left-3 size-4 text-muted-foreground" />
              <input className={cn(inputClass, "pl-9")} value={term} onChange={(e) => setTerm(e.target.value)}
                onKeyDown={(e) => { if (e.key === "Escape") setTerm(""); if (e.key === "Enter" && results[0]) jump(results[0].key, results[0].line.index); }}
                placeholder="Buscar nos 4 manuais: cancelar, alergia, preço…" aria-label="Buscar nos manuais" />
            </label>
            {wanted.length >= 2 && (
              <div className="mt-2 max-h-72 space-y-1 overflow-y-auto rounded-xl border border-border bg-card p-2">
                {!results.length && <p className="p-2 text-sm text-muted-foreground">Nada encontrado.</p>}
                {results.map(({ key, line }) => (
                  <button key={`${key}-${line.index}`} type="button" onClick={() => jump(key, line.index)}
                    className="block w-full cursor-pointer rounded-lg p-2 text-left hover:bg-muted">
                    <span className={cn("text-[10px] font-black uppercase tracking-widest", STATIONS[key].text)}>{STATIONS[key].verb}</span>
                    <span className="block truncate text-sm font-semibold">{line.title || line.body}</span>
                    {line.title && <span className="block truncate text-xs text-muted-foreground">{line.body}</span>}
                  </button>
                ))}
              </div>
            )}
          </div>

          <div role="tablist" aria-label="Estações do manual" className="grid grid-cols-2 gap-2 md:grid-cols-4">
            {MANUALS.map(([k], i) => {
              const station = STATIONS[k], on = tab === k;
              return (
                <button key={k} type="button" role="tab" aria-selected={on} onClick={() => open(k)}
                  className={cn("cursor-pointer rounded-2xl border p-3 text-left transition", on ? cn("shadow-[0_0_24px]", station.active) : "border-border bg-card/60 hover:bg-muted")}>
                  <span className="flex items-center justify-between">
                    <station.icon aria-hidden className={cn("size-5", station.text)} />
                    <span aria-hidden className="text-2xl font-black tabular-nums text-muted-foreground/30">{String(i + 1).padStart(2, "0")}</span>
                  </span>
                  <span className="mt-2 block text-lg font-black tracking-tight">{station.verb}</span>
                  <span className={cn("block text-xs font-semibold", parsed[k].length ? "text-muted-foreground" : "text-amber-500")}>
                    {parsed[k].length ? station.count(parsed[k]) : "vazio"}
                  </span>
                </button>
              );
            })}
          </div>
        </div>
      </Card>

      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <h2 className="text-xl font-black tracking-tight">{title}</h2>
          <p className="text-sm text-muted-foreground">{hint}</p>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <AddButton label="Adicionar item" onClick={() => edit(null)} />
          <Btn variant="ghost" onClick={() => setAsText(true)}>Editar como texto</Btn>
        </div>
      </div>

      {!lines.length ? (
        <p className="rounded-2xl border border-dashed border-border p-8 text-center text-sm text-muted-foreground">
          Este manual está vazio. Adicione um item ou use o “Prompt IA e importação” no topo.
        </p>
      ) : tab === "sales_script" ? (
        <Sales key={toolKey} {...tool} />
      ) : tab === "onboarding_plan" ? (
        <Onboarding key={toolKey} {...tool} />
      ) : tab === "support_manual" ? (
        <Support key={toolKey} {...tool} />
      ) : (
        <Legal key={toolKey} {...tool} busy={busy}
          onValidate={(line) => {
            if (window.confirm(`Marcar “${line.title || line.body}” como validado? A marca “(validar)” sai do texto.`)) {
              void put("legal_checklist", writeLine(texts.legal_checklist, line.index, validated(line)));
            }
          }} />
      )}

      {editing && (
        <FieldsModal title={editing.line ? "Editar item" : "Novo item"}
          fields={[["title", "Título (ex.: Quando o pedido sair errado)"], ["body", "Instrução", "long"]]}
          value={{ title: editing.line?.title ?? "", body: editing.line?.body ?? "" }}
          onClose={() => setEditing(null)}
          onSave={(v) => {
            const line = joinLine(String(v.title ?? ""), String(v.body ?? ""));
            // Vazio num item existente apagaria sem aviso: para isso existe o botão Excluir.
            if (!line) return Promise.resolve(false);
            return put(editing.key, writeLine(texts[editing.key], editing.line?.index ?? null, line));
          }}
          onDelete={editing.line ? () => put(editing.key, writeLine(texts[editing.key], editing.line!.index, "")) : undefined} />
      )}
      {asText && (
        <FieldsModal title={title} fields={[[tab, "Um item por linha, no formato Título: instrução", "long"]]} value={{ [tab]: texts[tab] }}
          onClose={() => setAsText(false)} onSave={(v) => put(tab, String(v[tab] ?? ""))} />
      )}
    </MotionConfig>
  );
}
