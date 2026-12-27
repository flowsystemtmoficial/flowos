"use client";

// Blocos das telas de Mapeamento: editor de campos, seção de campos, lista de cartões e leitura de JSON.
import { useState, type ReactNode } from "react";
import { useAction } from "@/lib/imob-app/queries";
import { list, str, texts, type FieldDef, type Obj } from "@/lib/gestao/mapping";
import { useWorkspace, type Market } from "@/lib/gestao/business";
import { Btn, Card, Field, Modal, Page, QueryState, Select, inputClass } from "@/components/imobgrowth/app/ui";
import { P } from "@/lib/gestao/product";

/** Salva e devolve se deu certo. */
export type Save = (value: Obj) => Promise<boolean>;

export function useSave() {
  const { busy, run } = useAction();
  const save = async (fn: () => Promise<unknown>, ok = "Salvo.") => !!(await run(async () => (await fn(), true), ok));
  return { busy, save };
}

/** Carrega o mercado do ImobGrowth antes de mostrar a tela. */
export function MarketPage({ title, subtitle, actions, children }: {
  title: string; subtitle?: string; actions?: ReactNode; children: (market: Market) => ReactNode;
}) {
  const q = useWorkspace();
  return (
    <Page title={title} subtitle={subtitle} actions={actions}>
      <QueryState q={q} />
      {q.data && (q.data.market ? children(q.data.market) : <p className="text-sm text-muted-foreground">Mercado do {P.name} não encontrado.</p>)}
    </Page>
  );
}

const show = (v: unknown, kind: FieldDef[2]) =>
  kind === "lines" ? texts(v).join("\n") : typeof kind === "object" ? (kind[str(v)] ?? str(v)) : str(v);

export function FieldsModal({ title, fields, value, onSave, onClose, onDelete }: {
  title: string; fields: FieldDef[]; value: Obj; onSave: Save; onClose: () => void; onDelete?: () => Promise<boolean>;
}) {
  const [draft, setDraft] = useState<Record<string, string>>(() =>
    Object.fromEntries(fields.map(([k, , kind]) => [k, kind === "lines" ? texts(value[k]).join("\n") : str(value[k])])));
  const [busy, setBusy] = useState(false);
  const done = async (action: () => Promise<boolean>) => {
    setBusy(true);
    const ok = await action();
    setBusy(false);
    if (ok) onClose();
  };
  const submit = (e: React.FormEvent) => {
    e.preventDefault();
    // Só os campos alterados entram, para não converter o que não foi tocado.
    const next = { ...value };
    for (const [k, , kind] of fields) {
      const before = kind === "lines" ? texts(value[k]).join("\n") : str(value[k]);
      if (draft[k] !== before) next[k] = kind === "lines" ? draft[k].split("\n").map((l) => l.trim()).filter(Boolean) : draft[k].trim();
    }
    void done(() => onSave(next));
  };
  return (
    <Modal open onClose={onClose} title={title} wide>
      <form className="space-y-3" onSubmit={submit}>
        {fields.map(([k, label, kind]) => (
          <Field key={k} label={label}>
            {typeof kind === "object" ? (
              <Select placeholder="—" options={kind} value={draft[k]} onChange={(e) => setDraft({ ...draft, [k]: e.target.value })} />
            ) : kind ? (
              <textarea className={inputClass} rows={4} placeholder={kind === "lines" ? "Uma por linha" : undefined}
                value={draft[k]} onChange={(e) => setDraft({ ...draft, [k]: e.target.value })} />
            ) : (
              <input className={inputClass} value={draft[k]} onChange={(e) => setDraft({ ...draft, [k]: e.target.value })} />
            )}
          </Field>
        ))}
        <div className="flex gap-2">
          <Btn type="submit" loading={busy}>Salvar</Btn>
          {onDelete && (
            <Btn variant="danger" disabled={busy} onClick={() => { if (window.confirm("Excluir este item?")) void done(onDelete); }}>Excluir</Btn>
          )}
        </div>
      </form>
    </Modal>
  );
}

const Values = ({ fields, value }: { fields: FieldDef[]; value: Obj }) => (
  <dl className="space-y-2 text-sm">
    {fields.map(([k, label, kind]) => show(value[k], kind) && (
      <div key={k}>
        <dt className="text-xs text-muted-foreground">{label}</dt>
        <dd className="whitespace-pre-wrap break-words">{show(value[k], kind)}</dd>
      </div>
    ))}
  </dl>
);

export function Section({ title, hint, action, children }: { title: string; hint?: string; action?: ReactNode; children: ReactNode }) {
  return (
    <Card className="space-y-3">
      <div className="flex items-start justify-between gap-3">
        <div>
          <h2 className="font-bold">{title}</h2>
          {hint && <p className="text-xs text-muted-foreground">{hint}</p>}
        </div>
        {action}
      </div>
      {children}
    </Card>
  );
}

/** Um objeto com campos editáveis. */
export function FieldsSection({ title, hint, fields, value, onSave }: {
  title: string; hint?: string; fields: FieldDef[]; value: Obj; onSave: Save;
}) {
  const [open, setOpen] = useState(false);
  const filled = fields.some(([k, , kind]) => show(value[k], kind));
  return (
    <Section title={title} hint={hint} action={<Btn variant="ghost" onClick={() => setOpen(true)}>Editar</Btn>}>
      {filled ? <Values fields={fields} value={value} /> : <p className="text-sm text-muted-foreground">Nada preenchido.</p>}
      {open && <FieldsModal title={title} fields={fields} value={value} onSave={onSave} onClose={() => setOpen(false)} />}
    </Section>
  );
}

/** Lista de objetos: o primeiro campo é o nome do cartão. */
export function ListSection({ title, hint, fields, items, onSave, blank }: {
  title: string; hint?: string; fields: FieldDef[]; items: unknown; onSave: (items: Obj[]) => Promise<boolean>; blank?: () => Obj;
}) {
  const rows = list(items);
  const [editing, setEditing] = useState<number | null>(null);
  const [first, ...others] = fields;
  return (
    <Section title={title} hint={hint} action={<Btn variant="ghost" onClick={() => setEditing(rows.length)}>Adicionar</Btn>}>
      {!rows.length && <p className="text-sm text-muted-foreground">Nada cadastrado.</p>}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {rows.map((row, i) => (
          <button key={i} type="button" onClick={() => setEditing(i)}
            className="cursor-pointer space-y-2 rounded-lg border border-border p-3 text-left hover:bg-muted">
            <p className="font-semibold">{show(row[first[0]], first[2]) || "Sem nome"}</p>
            <Values fields={others} value={row} />
          </button>
        ))}
      </div>
      {editing !== null && (
        <FieldsModal title={title} fields={fields} value={rows[editing] ?? blank?.() ?? {}} onClose={() => setEditing(null)}
          onSave={(v) => onSave(editing < rows.length ? rows.map((r, i) => (i === editing ? v : r)) : [...rows, v])}
          onDelete={editing < rows.length ? () => onSave(rows.filter((_, i) => i !== editing)) : undefined} />
      )}
    </Section>
  );
}
