"use client";

// Peças comuns das telas de Revisão de Ciclos: rascunho e gravação, marcação de status, notas e placar.
import Link from "next/link";
import { useEffect, useState, type RefObject } from "react";
import { reviewOf, type Ciclo, type Review, type Status } from "@/lib/gestao/ciclos";
import { str, type Obj } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { Btn, inputClass } from "@/components/imobgrowth/app/ui";
import { useSave } from "../mapping-parts";
import { saveOdisseia } from "../OdisseiaScreen";

/** Uma Odisseia no ano escolhido. `temas` é o ano dela; `palavra`, o tema. */
export type Scope = { produto: string; label: string; temas: Obj; palavra: string };
/** O que toda tela recebe. `scopes` vem na ordem Geral, App, Web, Sites. */
export type ScreenProps = {
  ano: number;
  scopes: Scope[];
  /** Marca que há revisão não salva, para a troca de período avisar antes de descartar. */
  dirty: RefObject<boolean>;
  /** Abre outro ciclo no período dado. */
  open: (ciclo: Ciclo, numero?: number) => void;
};

export const SCOPE_COLORS = ["text-violet-500", "text-sky-500", "text-pink-500", "text-emerald-500"];

export const ScopeName = ({ index, label }: { index: number; label: string }) => (
  <p className={cn("text-[11px] font-bold uppercase tracking-wider", SCOPE_COLORS[index])}>{label}</p>
);

/** Compara como o servidor grava: sem espaços nas pontas, sem nota vazia e sem depender da ordem. */
const signature = (r: Review) =>
  JSON.stringify([
    r.veredito,
    r.itens.map((i) => `${i.tipo}|${i.texto}|${i.status}`).sort(),
    Object.entries(r.notas).map(([k, v]) => [k, str(v)]).filter(([, v]) => v).sort(),
  ]);

/** A revisão de um período nas quatro Odisseias: veredito e status por escopo; as notas, uma só, ficam no Geral. */
export function useReviews({ ano, scopes, dirty }: Pick<ScreenProps, "ano" | "scopes" | "dirty">, ciclo: Ciclo, numero = 0) {
  const saved = scopes.map((s) => reviewOf(s.temas, ciclo, numero));
  const [drafts, setDrafts] = useState(saved);
  const { busy, save } = useSave();
  const pending = drafts.map((d, i) => signature(d) !== signature(saved[i]));
  const changed = pending.some(Boolean);
  useEffect(() => {
    dirty.current = changed;
    return () => {
      dirty.current = false;
    };
  }, [dirty, changed]);
  const edit = (index: number, fn: (d: Review) => Review) => setDrafts((all) => all.map((d, i) => (i === index ? fn(d) : d)));
  return {
    drafts,
    changed,
    busy,
    savedAt: saved.map((r) => r.em).sort().reverse()[0] ?? "",
    /** Clicar de novo no veredito marcado desfaz. */
    verdict: (index: number, veredito: string) => edit(index, (d) => ({ ...d, veredito: d.veredito === veredito ? "" : veredito })),
    note: (key: string, value: string) => edit(0, (d) => ({ ...d, notas: { ...d.notas, [key]: value } })),
    mark: (index: number, tipo: string, texto: string, status: Status) =>
      edit(index, (d) => {
        const rest = d.itens.filter((i) => i.tipo !== tipo || i.texto !== texto);
        const same = d.itens.some((i) => i.tipo === tipo && i.texto === texto && i.status === status);
        return { ...d, itens: same ? rest : [...rest, { tipo, texto, status }] };
      }),
    /** Grava só os escopos alterados. `keep` descarta status de alvos que saíram do mapa. */
    submit: (keep?: (index: number) => { tipo: string; texto: string }[]) =>
      save(async () => {
        for (const [index, draft] of drafts.entries()) {
          if (!pending[index]) continue;
          const itens = keep ? draft.itens.filter((i) => keep(index).some((k) => k.tipo === i.tipo && k.texto === i.texto)) : draft.itens;
          await saveOdisseia(scopes[index].produto, ano, "salvarRevisaoCiclo", { ciclo, numero, revisao: { ...draft, itens } });
        }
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
