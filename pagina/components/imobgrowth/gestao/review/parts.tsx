"use client";

// Peças comuns das telas de Revisão de Ciclos: rascunho e gravação, marcação de status, notas e placar.
import Link from "next/link";
import { useEffect, useState, type RefObject } from "react";
import { reviewOf, type Ciclo, type Review, type Status } from "@/lib/imob-gestao/ciclos";
import { str, type Obj } from "@/lib/imob-gestao/mapping";
import { cn } from "@/lib/utils";
import { Btn, inputClass } from "../../app/ui";
import { useSave } from "../mapping-parts";
import { saveOdisseia } from "../OdisseiaScreen";

/** O que toda tela recebe. `temas` é o ano da Odisseia; `palavra`, o tema dele. */
export type ScreenProps = {
  produto: string;
  ano: number;
  temas: Obj;
  palavra: string;
  /** Marca que há revisão não salva, para a troca de período avisar antes de descartar. */
  dirty: RefObject<boolean>;
  /** Abre outro ciclo no período dado. */
  open: (ciclo: Ciclo, numero?: number) => void;
};

/** Compara como o servidor grava: sem espaços nas pontas, sem nota vazia e sem depender da ordem. */
const signature = (r: Review) =>
  JSON.stringify([
    r.veredito,
    r.itens.map((i) => `${i.tipo}|${i.texto}|${i.status}`).sort(),
    Object.entries(r.notas).map(([k, v]) => [k, str(v)]).filter(([, v]) => v).sort(),
  ]);

export function useReview({ produto, ano, temas, dirty }: ScreenProps, ciclo: Ciclo, numero = 0) {
  const saved = reviewOf(temas, ciclo, numero);
  const [draft, setDraft] = useState(saved);
  const { busy, save } = useSave();
  const changed = signature(draft) !== signature(saved);
  useEffect(() => {
    dirty.current = changed;
    return () => {
      dirty.current = false;
    };
  }, [dirty, changed]);
  return {
    draft,
    changed,
    busy,
    savedAt: saved.em,
    /** Clicar de novo no veredito marcado desfaz. */
    verdict: (veredito: string) => setDraft((d) => ({ ...d, veredito: d.veredito === veredito ? "" : veredito })),
    note: (key: string, value: string) => setDraft((d) => ({ ...d, notas: { ...d.notas, [key]: value } })),
    mark: (tipo: string, texto: string, status: Status) =>
      setDraft((d) => {
        const rest = d.itens.filter((i) => i.tipo !== tipo || i.texto !== texto);
        const same = d.itens.some((i) => i.tipo === tipo && i.texto === texto && i.status === status);
        return { ...d, itens: same ? rest : [...rest, { tipo, texto, status }] };
      }),
    /** `keep` descarta status de alvos que saíram do mapa. */
    submit: (keep?: { tipo: string; texto: string }[]) =>
      save(() => {
        const itens = keep ? draft.itens.filter((i) => keep.some((k) => k.tipo === i.tipo && k.texto === i.texto)) : draft.itens;
        return saveOdisseia(produto, ano, "salvarRevisaoCiclo", { ciclo, numero, revisao: { ...draft, itens } });
      }, "Revisão salva."),
  };
}

export const STATUS_STYLE: Record<Status, string> = {
  feito: "border-emerald-500 bg-emerald-500/15 text-emerald-500",
  parcial: "border-amber-500 bg-amber-500/15 text-amber-500",
  nao: "border-rose-500 bg-rose-500/15 text-rose-500",
};

export function Pick({ options, value, onPick, big }: {
  options: [string, string, string][]; value: string | undefined; onPick: (v: string) => void; big?: boolean;
}) {
  return (
    <div className="flex flex-wrap gap-2">
      {options.map(([key, label, style]) => (
        <button key={key} type="button" aria-pressed={value === key} onClick={() => onPick(key)}
          className={cn("cursor-pointer rounded-full border font-semibold transition",
            big ? "px-6 py-2.5 text-sm" : "px-2.5 py-1 text-xs",
            value === key ? style : "border-border text-muted-foreground hover:text-foreground")}>
          {label}
        </button>
      ))}
    </div>
  );
}

export const statusOptions = (labels: [string, string, string]): [string, string, string][] =>
  (["feito", "parcial", "nao"] as const).map((k, i) => [k, labels[i], STATUS_STYLE[k]]);

export function Notes({ fields, draft, onChange }: { fields: [string, string, string][]; draft: Review; onChange: (k: string, v: string) => void }) {
  return (
    <div className={cn("grid gap-3", fields.length > 1 && "md:grid-cols-3")}>
      {fields.map(([key, label, placeholder]) => (
        <label key={key} className="block rounded-2xl border border-border bg-card p-3">
          <span className="mb-2 block text-[11px] font-bold uppercase tracking-wider text-violet-500">{label}</span>
          <textarea className={inputClass} rows={4} maxLength={600} placeholder={placeholder}
            value={draft.notas[key] ?? ""} onChange={(e) => onChange(key, e.target.value)} />
        </label>
      ))}
    </div>
  );
}

export function SaveBar({ changed, busy, savedAt, onSave }: { changed: boolean; busy: boolean; savedAt: string; onSave: () => void }) {
  return (
    <div className="sticky bottom-3 z-10 flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-border bg-background p-3 pr-20 shadow-lg">
      <p className={cn("text-sm", changed ? "font-semibold text-amber-500" : "text-muted-foreground")}>
        {changed ? "Alterações não salvas" : savedAt ? `Revisado em ${new Date(savedAt).toLocaleDateString("pt-BR")}` : "Ainda sem revisão"}
      </p>
      <Btn onClick={onSave} loading={busy} disabled={!changed}>Salvar revisão</Btn>
    </div>
  );
}

/** Anel de placar; `pct` nulo = sem alvos. */
export function Ring({ pct, size = 96 }: { pct: number | null; size?: number }) {
  const color = pct === null ? "var(--border)" : pct >= 70 ? "#10B981" : pct >= 40 ? "#F59E0B" : "#F43F5E";
  return (
    <div className="flex shrink-0 items-center justify-center rounded-full"
      style={{ width: size, height: size, background: `conic-gradient(${color} ${(pct ?? 0) * 3.6}deg, var(--muted) 0deg)` }}>
      <span className="flex items-center justify-center rounded-full bg-card font-black tabular-nums"
        style={{ width: size - 16, height: size - 16, fontSize: size / 4.5 }}>
        {pct === null ? "—" : `${pct}%`}
      </span>
    </div>
  );
}

export const DefineLink = ({ children = "Definir na Odisseia" }: { children?: string }) => (
  <Link href="/gestao/odisseia" className="text-xs font-semibold text-violet-500 hover:underline">{children}</Link>
);
