"use client";

// Peças do painel do restaurante: tabela, cadastro (listar/criar/editar/remover), abas, período e números.
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { Pencil, Plus, Trash2 } from "lucide-react";
import { useState, type ReactNode } from "react";
import { toast } from "sonner";
import { Btn, Card, Empty, Field, inputClass, Modal, QueryState, Select } from "@/components/imobgrowth/app/ui";
import { query } from "@/lib/restaurante/api";
import { monthStart, today } from "@/lib/restaurante/format";
import { cn } from "@/lib/utils";

/** Consulta `grill:*` com cache por caminho + argumentos. */
export function useGrill<T>(path: string, args: object = {}, enabled = true) {
  return useQuery({ queryKey: [path, args], queryFn: () => query<T>(path, args), enabled });
}

/** Executa uma gravação: avisa o resultado e recarrega as consultas. Devolve `true` se deu certo. */
export function useAction() {
  const client = useQueryClient();
  const [busy, setBusy] = useState(false);
  async function run(fn: () => Promise<unknown>, done = "Salvo") {
    setBusy(true);
    try {
      await fn();
      toast.success(done);
      await client.invalidateQueries();
      return true;
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "Não foi possível concluir.");
      return false;
    } finally {
      setBusy(false);
    }
  }
  return { busy, run };
}

export type Column<T> = { label: string; render: (row: T) => ReactNode; right?: boolean };

export function Table<T>({ rows, columns, actions, empty = "Nada por aqui ainda." }: {
  rows: T[]; columns: Column<T>[]; actions?: (row: T) => ReactNode; empty?: string;
}) {
  if (!rows.length) return <Empty>{empty}</Empty>;
  return (
    <div className="overflow-x-auto rounded-2xl border border-border bg-card">
      <table className="w-full text-sm">
        <thead>
          <tr className="border-b border-border text-left text-xs text-muted-foreground">
            {columns.map((c) => <th key={c.label} className={cn("px-3 py-2.5 font-medium", c.right && "text-right")}>{c.label}</th>)}
            {actions && <th />}
          </tr>
        </thead>
        <tbody>
          {rows.map((row, i) => (
            <tr key={i} className="border-b border-border last:border-0">
              {columns.map((c) => <td key={c.label} className={cn("px-3 py-2.5", c.right && "text-right tabular-nums")}>{c.render(row)}</td>)}
              {actions && <td className="px-3 py-1.5"><div className="flex justify-end gap-1.5">{actions(row)}</div></td>}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

export type FieldDef = {
  key: string;
  label: string;
  type?: "text" | "number" | "money" | "date" | "time" | "color" | "select" | "checkbox" | "textarea" | "password";
  options?: Record<string, string>;
  /** Opções que dependem do resto do formulário; o valor é limpo quando deixa de ser oferecido. */
  optionsFor?: (values: Values) => Record<string, string>;
  required?: boolean;
  /** Ocupa a largura toda. */
  full?: boolean;
  /** Só aparece na criação. */
  createOnly?: boolean;
};
export type Values = Record<string, string | boolean>;

/** Valores do formulário a partir de um registro (ou vazio). */
export function toValues(fields: FieldDef[], row?: object, defaults: Values = {}): Values {
  const source = (row ?? {}) as Record<string, unknown>;
  return Object.fromEntries(
    fields.map((f) => {
      const v = source[f.key] ?? defaults[f.key];
      if (f.type === "checkbox") return [f.key, v === true];
      return [f.key, v === undefined || v === null ? "" : String(v)];
    }),
  );
}

export function FormModal({ title, fields, initial, onClose, onSave, children, wide, saveLabel = "Salvar", blocked }: {
  title: string; fields: FieldDef[]; initial: Values; onClose: () => void;
  onSave: (values: Values) => Promise<boolean>; children?: ReactNode; wide?: boolean; saveLabel?: string;
  /** Trava o Salvar enquanto algo do formulário ainda não terminou (ex.: envio de arquivo). */
  blocked?: boolean;
}) {
  const [values, setValues] = useState(initial);
  const [busy, setBusy] = useState(false);
  const set = (key: string, value: string | boolean) => setValues((v) => {
    const next = { ...v, [key]: value };
    for (const f of fields) {
      if (f.key !== key && f.optionsFor && next[f.key] && !(String(next[f.key]) in f.optionsFor(next))) next[f.key] = "";
    }
    return next;
  });
  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    const ok = await onSave(values);
    setBusy(false);
    if (ok) onClose();
  }
  return (
    <Modal open onClose={onClose} title={title} wide={wide}>
      <form onSubmit={submit} className="grid gap-3 sm:grid-cols-2">
        {fields.map((f) =>
          f.type === "checkbox" ? (
            <label key={f.key} className={cn("flex items-center gap-2 text-sm", f.full && "sm:col-span-2")}>
              <input type="checkbox" checked={values[f.key] === true} onChange={(e) => set(f.key, e.target.checked)} />
              {f.label}
            </label>
          ) : (
            <Field key={f.key} label={f.label} className={cn(f.full && "sm:col-span-2")}>
              {f.type === "select" ? (
                <Select options={f.optionsFor?.(values) ?? f.options ?? {}} placeholder={f.required ? "Escolha" : "—"} required={f.required}
                  value={String(values[f.key] ?? "")} onChange={(e) => set(f.key, e.target.value)} />
              ) : f.type === "textarea" ? (
                <textarea className={inputClass} rows={3} required={f.required} value={String(values[f.key] ?? "")}
                  onChange={(e) => set(f.key, e.target.value)} />
              ) : (
                <input
                  className={cn(inputClass, f.type === "color" && "h-10 p-1")}
                  type={f.type === "money" || f.type === "number" ? "number" : (f.type ?? "text")}
                  step={f.type === "money" ? "0.01" : f.type === "number" ? "any" : undefined}
                  min={f.type === "money" ? "0" : undefined}
                  required={f.required}
                  value={String(values[f.key] ?? "")}
                  onChange={(e) => set(f.key, e.target.value)}
                />
              )}
            </Field>
          ),
        )}
        {children && <div className="sm:col-span-2">{children}</div>}
        <div className="flex justify-end gap-2 sm:col-span-2">
          <Btn variant="ghost" onClick={onClose}>Cancelar</Btn>
          <Btn type="submit" loading={busy} disabled={blocked}>{saveLabel}</Btn>
        </div>
      </form>
    </Modal>
  );
}

/** Confirma e remove. */
export function RemoveBtn({ what, onRemove }: { what: string; onRemove: () => Promise<unknown> }) {
  const { busy, run } = useAction();
  return (
    <Btn variant="danger" className="px-2" loading={busy} aria-label={`Remover ${what}`}
      onClick={() => window.confirm(`Remover ${what}?`) && run(onRemove, "Removido")}>
      <Trash2 className="size-4" />
    </Btn>
  );
}

/** Cadastro simples sobre os handlers `grill:*`. */
export function Crud<T extends object>({ list, args, fields, columns, defaults, addLabel = "Novo", create, update, remove, name, rows, actions, canChange }: {
  list: string;
  args?: object;
  fields: FieldDef[];
  columns: Column<T>[];
  defaults?: Values;
  addLabel?: string;
  create?: (v: Values) => Promise<unknown>;
  update?: (row: T, v: Values) => Promise<unknown>;
  remove?: (row: T) => Promise<unknown>;
  /** Como chamar o registro na confirmação de remoção. */
  name?: (row: T) => string;
  rows?: (data: unknown) => T[];
  actions?: (row: T) => ReactNode;
  /** Falso esconde editar e remover da linha. */
  canChange?: (row: T) => boolean;
}) {
  const q = useGrill<unknown>(list, args);
  const { run } = useAction();
  const [editing, setEditing] = useState<T | "new" | null>(null);
  const data = q.data === undefined ? [] : rows ? rows(q.data) : ((q.data ?? []) as T[]);
  return (
    <div className="space-y-3">
      {create && (
        <div className="flex justify-end">
          <Btn onClick={() => setEditing("new")}><Plus className="size-4" />{addLabel}</Btn>
        </div>
      )}
      <QueryState q={q} />
      {q.data !== undefined && (
        <Table
          rows={data}
          columns={columns}
          actions={(update || remove || actions) ? (row) => (
            <>
              {actions?.(row)}
              {update && (canChange?.(row) ?? true) && (
                <Btn variant="ghost" className="px-2" aria-label="Editar" onClick={() => setEditing(row)}>
                  <Pencil className="size-4" />
                </Btn>
              )}
              {remove && (canChange?.(row) ?? true) && <RemoveBtn what={name?.(row) ?? "este registro"} onRemove={() => remove(row)} />}
            </>
          ) : undefined}
        />
      )}
      {editing && (
        <FormModal
          title={editing === "new" ? addLabel : "Editar"}
          fields={editing === "new" ? fields : fields.filter((f) => !f.createOnly)}
          initial={toValues(fields, editing === "new" ? undefined : editing, defaults)}
          onClose={() => setEditing(null)}
          onSave={(v) => run(() => (editing === "new" ? create!(v) : update!(editing, v)))}
        />
      )}
    </div>
  );
}

export function Tabs({ tabs }: { tabs: { label: string; content: () => ReactNode }[] }) {
  const [current, setCurrent] = useState(tabs[0].label);
  const tab = tabs.find((t) => t.label === current) ?? tabs[0];
  return (
    <div className="space-y-4">
      <div className="flex gap-1 overflow-x-auto border-b border-border">
        {tabs.map((t) => (
          <button key={t.label} type="button" onClick={() => setCurrent(t.label)}
            className={cn("cursor-pointer whitespace-nowrap border-b-2 px-3 py-2 text-sm font-medium",
              t.label === tab.label ? "border-primary text-foreground" : "border-transparent text-muted-foreground hover:text-foreground")}>
            {t.label}
          </button>
        ))}
      </div>
      <div key={tab.label}>{tab.content()}</div>
    </div>
  );
}

export type Range = { from: string; to: string };

const addDays = (day: string, days: number) => new Date(Date.parse(`${day}T00:00:00Z`) + days * 86_400_000).toISOString().slice(0, 10);

/** Filtro de período; por padrão, do dia 1º até hoje (`daysAhead` estende o fim para o futuro). */
export function Period({ children, daysAhead = 0 }: {
  children: (range: Range, include: (day: string) => void) => ReactNode; daysAhead?: number;
}) {
  const [range, setRange] = useState<Range>(() => ({ from: monthStart(), to: addDays(today(), daysAhead) }));
  // Alarga o período para mostrar um registro recém-gravado fora dele.
  const include = (day: string) => setRange((r) => ({ from: day < r.from ? day : r.from, to: day > r.to ? day : r.to }));
  return (
    <div className="space-y-4">
      <div className="flex flex-wrap gap-3">
        <Field label="De"><input type="date" className={inputClass} value={range.from} onChange={(e) => e.target.value && setRange((r) => ({ ...r, from: e.target.value }))} /></Field>
        <Field label="Até"><input type="date" className={inputClass} value={range.to} onChange={(e) => e.target.value && setRange((r) => ({ ...r, to: e.target.value }))} /></Field>
      </div>
      {children(range, include)}
    </div>
  );
}

export function Stats({ items }: { items: [label: string, value: ReactNode][] }) {
  return (
    <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
      {items.map(([label, value]) => (
        <Card key={label}>
          <p className="text-xs text-muted-foreground">{label}</p>
          <p className="mt-1 text-xl font-bold tabular-nums">{value}</p>
        </Card>
      ))}
    </div>
  );
}

/** Lista `{ _id/id, name }` → opções de um `select`. */
export function toOptions<T>(rows: T[] | undefined, id: (r: T) => string, label: (r: T) => string) {
  return Object.fromEntries((rows ?? []).map((r) => [id(r), label(r)]));
}
