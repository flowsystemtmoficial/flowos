"use client";

// Dados da loja e fiscais, mesas e taxa de serviço, e os cadastros que o PDV usa.
import { useState } from "react";
import { Btn, Card, Field, inputClass, Page, QueryState, Select } from "@/components/imobgrowth/app/ui";
import { mutate } from "@/lib/restaurante/api";
import { Crud, Tabs, toValues, useAction, useGrill, type FieldDef, type Values } from "./kit";

const ADDRESS: FieldDef[] = [
  { key: "zip", label: "CEP" },
  { key: "street", label: "Rua" },
  { key: "number", label: "Número" },
  { key: "complement", label: "Complemento" },
  { key: "neighborhood", label: "Bairro" },
  { key: "city", label: "Cidade" },
  { key: "state", label: "UF" },
];
const STORE: FieldDef[] = [
  { key: "name", label: "Nome da loja", required: true, full: true },
  { key: "description", label: "Descrição", type: "textarea", full: true },
  { key: "phone", label: "Telefone" },
  { key: "whatsapp", label: "WhatsApp" },
  { key: "email", label: "E-mail" },
  { key: "instagram", label: "Instagram" },
  { key: "hours", label: "Horário de funcionamento", type: "textarea", full: true },
  ...ADDRESS,
];
const FISCAL: FieldDef[] = [
  { key: "legalName", label: "Razão social", full: true },
  { key: "tradeName", label: "Nome fantasia" },
  { key: "cnpj", label: "CNPJ" },
  { key: "stateRegistration", label: "Inscrição estadual" },
  { key: "municipalRegistration", label: "Inscrição municipal" },
  { key: "taxRegime", label: "Regime tributário", type: "select", options: { mei: "MEI", simples: "Simples Nacional", presumido: "Lucro presumido", real: "Lucro real" } },
  ...ADDRESS,
];

function ProfileForm({ fields, initial, save }: { fields: FieldDef[]; initial: Values; save: string }) {
  const [values, setValues] = useState(initial);
  const { busy, run } = useAction();
  return (
    <Card>
      <form className="grid gap-3 sm:grid-cols-2" onSubmit={(e) => { e.preventDefault(); run(() => mutate(save, values)); }}>
        {fields.map((f) => (
          <Field key={f.key} label={f.label} className={f.full ? "sm:col-span-2" : undefined}>
            {f.type === "select" ? (
              <Select options={f.options ?? {}} placeholder="—" value={String(values[f.key])} onChange={(e) => setValues({ ...values, [f.key]: e.target.value })} />
            ) : f.type === "textarea" ? (
              <textarea className={inputClass} rows={2} value={String(values[f.key])} onChange={(e) => setValues({ ...values, [f.key]: e.target.value })} />
            ) : (
              <input className={inputClass} required={f.required} value={String(values[f.key])} onChange={(e) => setValues({ ...values, [f.key]: e.target.value })} />
            )}
          </Field>
        ))}
        <div className="flex justify-end sm:col-span-2"><Btn type="submit" loading={busy}>Salvar</Btn></div>
      </form>
    </Card>
  );
}

function Profile({ fields, get, save }: { fields: FieldDef[]; get: string; save: string }) {
  const q = useGrill<object>(get);
  return (
    <>
      <QueryState q={q} />
      {q.data && <ProfileForm fields={fields} initial={toValues(fields, q.data)} save={save} />}
    </>
  );
}

type Config = { serviceFeePercent: number; serviceFeeEnabled: boolean; tableNumbers?: number[] };

/** "1-20, 25" → [1…20, 25]. */
function parseTables(text: string) {
  return text.split(",").flatMap((part) => {
    const [a, b] = part.split("-").map((n) => Number(n.trim()));
    if (!a) return [];
    return b && b >= a ? Array.from({ length: Math.min(b - a + 1, 100) }, (_, i) => a + i) : [a];
  });
}

function formatTables(numbers: number[] = []) {
  const sorted = [...numbers].sort((a, b) => a - b);
  const parts: string[] = [];
  for (let i = 0; i < sorted.length; i++) {
    let end = i;
    while (sorted[end + 1] === sorted[end] + 1) end++;
    parts.push(end > i ? `${sorted[i]}-${sorted[end]}` : String(sorted[i]));
    i = end;
  }
  return parts.join(", ");
}

function SalonForm({ config }: { config: Config }) {
  const { busy, run } = useAction();
  const [percent, setPercent] = useState(String(config.serviceFeePercent));
  const [enabled, setEnabled] = useState(config.serviceFeeEnabled);
  const [tables, setTables] = useState(formatTables(config.tableNumbers));
  return (
    <Card>
      <form className="space-y-3" onSubmit={(e) => {
        e.preventDefault();
        const numbers = parseTables(tables);
        run(() => mutate("grill:config:update", {
          serviceFeePercent: Number(percent), serviceFeeEnabled: enabled, ...(numbers.length ? { tableNumbers: numbers } : {}),
        }));
      }}>
        <label className="flex items-center gap-2 text-sm"><input type="checkbox" checked={enabled} onChange={(e) => setEnabled(e.target.checked)} />Cobrar taxa de serviço</label>
        <Field label="Taxa de serviço (%)"><input type="number" required min="0" max="100" step="0.5" className={`${inputClass} max-w-40`} value={percent} onChange={(e) => setPercent(e.target.value)} /></Field>
        <Field label="Mesas do salão (ex.: 1-20, 25)"><input className={inputClass} value={tables} onChange={(e) => setTables(e.target.value)} /></Field>
        <div className="flex justify-end"><Btn type="submit" loading={busy}>Salvar</Btn></div>
      </form>
    </Card>
  );
}

function Salon() {
  const q = useGrill<Config>("grill:config:get");
  return (
    <>
      <QueryState q={q} />
      {q.data && <SalonForm config={q.data} />}
    </>
  );
}

type Row = { _id: string; name: string; isDefault?: boolean; color?: string; startTime?: string; endTime?: string };

/** Cadastro de nome (mais cor ou horários), no padrão `<prefixo>:list|create|update|remove`. */
function Catalog({ prefix, addLabel, extra = [] }: { prefix: string; addLabel: string; extra?: FieldDef[] }) {
  return (
    <Crud<Row>
      list={`${prefix}:list`} addLabel={addLabel} name={(r) => r.name}
      fields={[{ key: "name", label: "Nome", required: true }, ...extra]}
      columns={[
        { label: "Nome", render: (r) => r.name },
        ...extra.map((f) => ({
          label: f.label,
          render: (r: Row) => (f.type === "color" ? <span className="inline-block size-4 rounded-full" style={{ background: r.color }} /> : String(r[f.key as keyof Row] ?? "—")),
        })),
      ]}
      create={(v) => mutate(`${prefix}:create`, v)}
      update={(r, v) => mutate(`${prefix}:update`, { id: r._id, ...v })}
      remove={(r) => mutate(`${prefix}:remove`, { id: r._id })}
    />
  );
}

export default function LojaScreen() {
  return (
    <Page title="Loja" subtitle="Vale para o PDV e para o app do garçom">
      <Tabs tabs={[
        { label: "Dados da loja", content: () => <Profile fields={STORE} get="grill:storeProfile:get" save="grill:storeProfile:update" /> },
        { label: "Salão", content: () => <Salon /> },
        { label: "Dados fiscais", content: () => <Profile fields={FISCAL} get="grill:fiscalProfile:get" save="grill:fiscalProfile:update" /> },
        { label: "Motivos de cancelamento", content: () => <Catalog prefix="grill:cancelReasons" addLabel="Novo motivo" /> },
        { label: "Status das vendas", content: () => <Catalog prefix="grill:saleStatuses" addLabel="Novo status" extra={[{ key: "color", label: "Cor", type: "color" }]} /> },
        { label: "Turnos", content: () => <Catalog prefix="grill:shifts" addLabel="Novo turno" extra={[{ key: "startTime", label: "Início", type: "time", required: true }, { key: "endTime", label: "Fim", type: "time", required: true }]} /> },
        { label: "Canais de venda", content: () => <Catalog prefix="grill:salesChannels" addLabel="Novo canal" /> },
      ]} />
    </Page>
  );
}
