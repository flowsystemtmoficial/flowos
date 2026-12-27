"use client";

import { useState } from "react";
import { INFRA_KEY } from "@/lib/imob-gestao/queries";
import { cn } from "@/lib/utils";
import { Btn, Field, Modal, Select, inputClass } from "../../app/ui";
import { AREAS, BONDS, FRONTS, SITUATIONS, toInput, type Member, type Team } from "./model";

/** Aceita "1.500,50". */
const toNumber = (v: string) => Number(v.trim().replaceAll(".", "").replace(",", ".")) || 0;

export function MemberModal({ member: m, preset, busy, onClose, onSave, onRemove }: {
  member?: Member; preset?: Partial<Member>; busy: boolean; onClose: () => void; onSave: (m: Member) => void; onRemove: () => void;
}) {
  const start = m ?? preset;
  const [draft, setDraft] = useState({
    situacao: start?.situacao ?? "atual",
    funcao: start?.funcao ?? "",
    nome: start?.nome ?? "",
    habilidades: (start?.habilidades ?? []).join("\n"),
    area: start?.area ?? INFRA_KEY,
    vinculo: start?.vinculo ?? "socio",
    horasSemana: toInput(start?.horasSemana),
    disponibilidade: start?.disponibilidade ?? "",
    custoMensal: toInput(start?.custoMensal),
    quando: start?.quando ?? "",
  });
  const [lider, setLider] = useState(start?.lider ?? false);
  const [frentes, setFrentes] = useState<string[]>(start?.frentes ?? []);
  const bind = (key: keyof typeof draft) => ({
    value: draft[key],
    onChange: (e: React.ChangeEvent<HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement>) => setDraft({ ...draft, [key]: e.target.value }),
  });
  const toggle = (key: string) => setFrentes(frentes.includes(key) ? frentes.filter((f) => f !== key) : [...frentes, key]);

  const submit = (e: React.FormEvent) => {
    e.preventDefault();
    const funcao = draft.funcao.trim();
    if (!funcao) return;
    onSave({
      ...draft,
      funcao,
      nome: draft.nome.trim(),
      habilidades: draft.habilidades.split("\n").map((l) => l.trim()).filter(Boolean).slice(0, 20),
      horasSemana: toNumber(draft.horasSemana),
      disponibilidade: draft.disponibilidade.trim(),
      custoMensal: toNumber(draft.custoMensal),
      quando: draft.situacao === "planejado" ? draft.quando.trim() : "",
      lider,
      frentes,
    });
  };

  return (
    <Modal open onClose={onClose} title={m ? "Editar pessoa" : draft.situacao === "planejado" ? "Abrir vaga" : "Recrutar"} wide>
      <form className="grid gap-3 sm:grid-cols-2" onSubmit={submit}>
        <Field label="Situação"><Select options={SITUATIONS} {...bind("situacao")} /></Field>
        <Field label="Função (obrigatório)"><input className={inputClass} required maxLength={120} {...bind("funcao")} /></Field>
        <Field label="Nome (opcional)"><input className={inputClass} maxLength={120} {...bind("nome")} /></Field>
        <Field label="Área"><Select options={AREAS} {...bind("area")} /></Field>
        <fieldset className="space-y-1 sm:col-span-2">
          <legend className="text-xs font-medium text-muted-foreground">Frentes que cobre</legend>
          <div className="flex flex-wrap gap-2">
            {FRONTS.map((f) => (
              <button key={f.key} type="button" aria-pressed={frentes.includes(f.key)} title={f.hint} onClick={() => toggle(f.key)}
                className={cn("cursor-pointer rounded-full border px-3 py-1.5 text-sm font-semibold transition",
                  frentes.includes(f.key) ? "border-primary bg-primary text-primary-foreground" : "border-border text-muted-foreground hover:bg-muted")}>
                {f.label}
              </button>
            ))}
          </div>
        </fieldset>
        <Field label="Habilidades (uma por linha)" className="sm:col-span-2"><textarea className={inputClass} rows={3} {...bind("habilidades")} /></Field>
        <Field label="Vínculo"><Select options={BONDS} {...bind("vinculo")} /></Field>
        <Field label="Horas por semana"><input className={inputClass} inputMode="decimal" {...bind("horasSemana")} /></Field>
        <Field label="Quando está disponível" className="sm:col-span-2">
          <textarea className={inputClass} rows={2} maxLength={300} placeholder="Trabalho das 7h30 às 17h24; só noites e fins de semana" {...bind("disponibilidade")} />
        </Field>
        <Field label="Custo por mês (R$)"><input className={inputClass} inputMode="decimal" {...bind("custoMensal")} /></Field>
        {draft.situacao === "planejado" && (
          <Field label="Quando entra (ex.: mar/2027)"><input className={inputClass} maxLength={40} {...bind("quando")} /></Field>
        )}
        <label className="flex cursor-pointer items-center gap-2 text-sm sm:col-span-2">
          <input type="checkbox" checked={lider} onChange={(e) => setLider(e.target.checked)} /> Lidera a área
        </label>
        <div className="flex gap-2 sm:col-span-2">
          <Btn type="submit" loading={busy}>Salvar</Btn>
          {m && <Btn variant="danger" disabled={busy} onClick={onRemove}>Remover</Btn>}
        </div>
      </form>
    </Modal>
  );
}

export function BudgetModal({ team, busy, onClose, onSave }: {
  team: Team; busy: boolean; onClose: () => void; onSave: (patch: Partial<Team>) => void;
}) {
  const [value, setValue] = useState(toInput(team.orcamentoContratacaoMensal));
  const [notes, setNotes] = useState(team.observacoes ?? "");
  return (
    <Modal open onClose={onClose} title="Contratação em 2027">
      <form className="space-y-3" onSubmit={(e) => {
        e.preventDefault();
        onSave({ orcamentoContratacaoMensal: toNumber(value), observacoes: notes.trim() });
      }}>
        <Field label="Quanto dá para gastar por mês (R$)">
          <input className={inputClass} inputMode="decimal" value={value} onChange={(e) => setValue(e.target.value)} />
        </Field>
        <Field label="Observações (condição para contratar, prioridade…)">
          <textarea className={inputClass} rows={4} maxLength={1000} value={notes} onChange={(e) => setNotes(e.target.value)} />
        </Field>
        <Btn type="submit" loading={busy}>Salvar</Btn>
      </form>
    </Modal>
  );
}
