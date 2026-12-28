"use client";

// Editor da etapa escolhida no funil. Montar com `key` da etapa: os campos numéricos guardam o texto digitado.
import { ArrowDown, ArrowUp, ExternalLink } from "lucide-react";
import { useState } from "react";
import { toField, toNumber } from "@/lib/gestao/business";
import { stageDate, type Funnel, type Stage } from "@/lib/gestao/funnel";
import { Btn, Card, Field, inputClass } from "@/components/imobgrowth/app/ui";
import { Kicker } from "../market/parts";
import { Progress } from "../parts";

/** Campo numérico que guarda o texto digitado (vírgula) e devolve número ou null. */
export function NumberField({ label, value, onChange }: { label: string; value: number | null; onChange: (v: number | null) => void }) {
  const [text, setText] = useState(value === 0 ? "0" : toField(value));
  return (
    <Field label={label}>
      <input className={inputClass} inputMode="decimal" value={text}
        onChange={(e) => {
          setText(e.target.value);
          const t = e.target.value.trim();
          onChange(t === "" || t === "-" ? null : toNumber(t));
        }} />
    </Field>
  );
}

export function StagePanel({ f, index, goal, onChange, onFlag, onMove, onRemove }: {
  f: Funnel; index: number; goal: number | null;
  onChange: (patch: Partial<Stage>) => void;
  onFlag: (key: "venda" | "lead", checked: boolean) => void;
  onMove: (delta: number) => void;
  onRemove: () => void;
}) {
  const e = f.etapas[index];
  const isModel = f.kind === "modelo";
  const date = stageDate(f, e);
  const done = e.checklist.filter((c) => c.ok).length;
  const list = (next: Stage["checklist"]) => onChange({ checklist: next });
  const text = (label: string, value: string, key: "nome" | "medida" | "link" | "notas", rows = 1) => (
    <Field label={label}>
      {rows > 1
        ? <textarea className={inputClass} rows={rows} value={value} onChange={(ev) => onChange({ [key]: ev.target.value })} />
        : <input className={inputClass} value={value} onChange={(ev) => onChange({ [key]: ev.target.value })} />}
    </Field>
  );

  return (
    <Card className="space-y-4">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <Kicker className="text-primary">Etapa {index + 1} de {f.etapas.length}{date && ` · ${date.split("-").reverse().join("/")}`}</Kicker>
          <h3 className="text-xl font-black tracking-tight">{e.nome || "Etapa"}</h3>
        </div>
        {!isModel && goal != null && (
          <div className="text-right">
            <div className="text-3xl font-black tabular-nums">{Math.round(goal)}</div>
            <div className="text-xs text-muted-foreground">meta · {e.medida}</div>
          </div>
        )}
      </div>

      <div className="grid gap-3 sm:grid-cols-2">
        {text("Nome da etapa", e.nome, "nome")}
        {text("O que se conta", e.medida, "medida")}
      </div>
      <div className="grid gap-3 sm:grid-cols-2">
        {!isModel && <NumberField label="Número real" value={e.real} onChange={(v) => onChange({ real: v })} />}
        {e.fixa == null && <NumberField label="Taxa esperada (%)" value={e.taxa} onChange={(v) => onChange({ taxa: v == null ? null : Math.min(100, Math.max(0, v)) })} />}
        <NumberField label="Quantidade fixa" value={e.fixa} onChange={(v) => onChange({ fixa: v })} />
        <NumberField label="Dias do dia D (-10, 2)" value={e.dias} onChange={(v) => onChange({ dias: Math.trunc(Math.min(365, Math.max(-365, v ?? 0))) })} />
      </div>
      <div className="flex flex-wrap gap-4 text-sm">
        {([["venda", "Aqui entra a venda"], ["lead", "Aqui capta o lead"]] as const).map(([k, label]) => (
          <label key={k} className="flex cursor-pointer items-center gap-2">
            <input type="checkbox" className="size-4" checked={e[k]} onChange={(ev) => onFlag(k, ev.target.checked)} />
            {label}
          </label>
        ))}
      </div>

      <div className="space-y-2">
        <div className="flex justify-between text-xs font-bold">
          <span>Checklist</span>
          <span className="text-muted-foreground">{done}/{e.checklist.length}</span>
        </div>
        <Progress done={done} total={e.checklist.length} />
        {e.checklist.map((c, k) => (
          <div key={k} className="flex items-center gap-2">
            <input type="checkbox" className="size-4" aria-label="Feito" checked={c.ok} onChange={(ev) => list(e.checklist.map((x, j) => (j === k ? { ...x, ok: ev.target.checked } : x)))} />
            <input className={inputClass} aria-label="O que fazer" placeholder="O que fazer" value={c.t} onChange={(ev) => list(e.checklist.map((x, j) => (j === k ? { ...x, t: ev.target.value } : x)))} />
            <Btn variant="ghost" aria-label="Remover item" onClick={() => list(e.checklist.filter((_, j) => j !== k))}>×</Btn>
          </div>
        ))}
        <Btn variant="ghost" disabled={e.checklist.length >= 20} onClick={() => list([...e.checklist, { t: "", ok: false }])}>Adicionar item</Btn>
      </div>

      {text("Link (página, grupo, anúncio…)", e.link, "link")}
      {/^https?:\/\//i.test(e.link) && (
        <a href={e.link} target="_blank" rel="noreferrer" className="inline-flex items-center gap-1 text-sm text-primary hover:underline">
          Abrir link <ExternalLink className="size-3.5" />
        </a>
      )}
      {text("Copy, roteiro e anotações", e.notas, "notas", 6)}

      <div className="flex justify-end gap-2 border-t border-border pt-3">
        <Btn variant="ghost" aria-label="Subir" disabled={index === 0} onClick={() => onMove(-1)}><ArrowUp className="size-4" /></Btn>
        <Btn variant="ghost" aria-label="Descer" disabled={index === f.etapas.length - 1} onClick={() => onMove(1)}><ArrowDown className="size-4" /></Btn>
        <Btn variant="danger" onClick={onRemove}>Remover etapa</Btn>
      </div>
    </Card>
  );
}
