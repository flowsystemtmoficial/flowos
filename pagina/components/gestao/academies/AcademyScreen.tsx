"use client";

import { useQuery } from "@tanstack/react-query";
import Link from "next/link";
import { useState } from "react";
import { Btn, Card, Empty, Field, Page, Pill, QueryState, Select, inputClass } from "@/components/imobgrowth/app/ui";
import { mutate, query } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { money, whatsappUrl } from "@/lib/gestao/tenants";
import { Kpi } from "../parts";
import { AcademyChecklist } from "./AcademyOnboarding";
import { LIFECYCLE, academyUrl, monthlyFee, useAcademies, type AcademyDetail } from "./data";

const date = (v?: string | null) => (v ? new Date(v).toLocaleDateString("pt-BR") : "—");
const INVOICE: Record<string, string> = { pending: "Pendente", paid: "Paga", cancelled: "Cancelada", canceled: "Cancelada" };

const formOf = (a: AcademyDetail) => ({
  name: a.name ?? "",
  appName: a.appName ?? "",
  ownerName: a.ownerName ?? "",
  phone: a.phone ?? "",
  logoUrl: a.logoUrl ?? "",
  primaryColor: a.primaryColor ?? "",
  secondaryColor: a.secondaryColor ?? "",
  lifecycleStatus: a.lifecycleStatus,
  monthly: ((a.contractedMonthlyCents || 0) / 100).toString(),
  setup: ((a.setupFeeCents || 0) / 100).toString(),
  billingDay: a.billingDay?.toString() ?? "",
  pilotEndsAt: a.pilotEndsAt ? a.pilotEndsAt.slice(0, 10) : "",
  lifecycleNotes: a.lifecycleNotes ?? "",
});

type Form = ReturnType<typeof formOf>;
const BRAND: (keyof Form)[] = ["name", "appName", "ownerName", "phone", "logoUrl", "primaryColor", "secondaryColor"];
const cents = (v: string) => Math.round(Number(v.replace(",", ".")) * 100) || 0;

export function AcademyScreen({ slug }: { slug: string }) {
  const list = useAcademies();
  const id = list.data?.find((a) => a.slug === slug)?.id;
  const q = useQuery({
    queryKey: ["fit:academy", id],
    queryFn: () => query<AcademyDetail>("organizations:getAdmin", { organizationId: id }),
    enabled: !!id,
  });
  return (
    <Page title={q.data?.name ?? "Academia"} actions={<Link href="/gestao/clientes"><Btn variant="ghost">Voltar</Btn></Link>}>
      <QueryState q={list.data ? q : list} />
      {list.data && !id && <Empty>Academia não encontrada.</Empty>}
      {/* A chave recomeça o formulário quando o servidor devolve outros valores. */}
      {q.data && <Editor key={JSON.stringify(formOf(q.data))} a={q.data} reload={() => void Promise.all([q.refetch(), list.refetch()])} />}
    </Page>
  );
}

function Editor({ a, reload }: { a: AcademyDetail; reload: () => void }) {
  const [initial] = useState(() => formOf(a));
  const [form, setForm] = useState(initial);
  const { busy, run } = useAction();
  const changed = (Object.keys(form) as (keyof Form)[]).filter((k) => form[k] !== initial[k]);

  const save = () =>
    void run(async () => {
      const brand = Object.fromEntries(changed.filter((k) => BRAND.includes(k)).map((k) => [k, form[k]]));
      if (Object.keys(brand).length) await mutate("organizations:updateBranding", { organizationId: a.id, ...brand });
      const has = (k: keyof Form) => changed.includes(k);
      const contract = {
        ...(has("lifecycleStatus") && { lifecycleStatus: form.lifecycleStatus }),
        ...(has("monthly") && { contractedMonthlyCents: cents(form.monthly) }),
        ...(has("setup") && { setupFeeCents: cents(form.setup) }),
        ...(has("billingDay") && { billingDay: Number(form.billingDay) || 10 }),
        ...(has("pilotEndsAt") && { pilotEndsAt: form.pilotEndsAt }),
        ...(has("lifecycleNotes") && { lifecycleNotes: form.lifecycleNotes }),
      };
      if (Object.keys(contract).length) await mutate("organizations:updateLifecycle", { organizationId: a.id, ...contract });
      reload();
    }, "Academia salva.");

  const set = (k: keyof Form) => (e: { target: { value: string } }) => setForm({ ...form, [k]: e.target.value });
  const input = (label: string, k: keyof Form, type = "text") => (
    <Field label={label}>
      <input className={inputClass} type={type} value={form[k]} onChange={set(k)} />
    </Field>
  );
  const whatsapp = whatsappUrl(a.phone);

  return (
    <>
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        <Kpi label="Mensalidade" value={money(monthlyFee(a))} />
        <Kpi label="Cliente desde" value={date(a.createdAt)} />
        <Kpi label="Faturas pendentes" value={a.invoices.filter((i) => i.status === "pending").length} />
        <Kpi label="Plano" value={a.platformPlan ?? "—"} />
      </div>

      <div className="flex flex-wrap gap-3 text-sm">
        {whatsapp && <a className="text-primary" href={whatsapp} target="_blank" rel="noreferrer">Chamar no WhatsApp</a>}
        <a className="text-primary" href={academyUrl(a.slug)} target="_blank" rel="noreferrer">Abrir o app da academia</a>
      </div>

      <Card className="grid gap-3 md:grid-cols-2">
        <h2 className="font-bold md:col-span-2">Cadastro e marca</h2>
        {input("Nome", "name")}
        {input("Nome do app", "appName")}
        {input("Dono", "ownerName")}
        {input("WhatsApp", "phone")}
        {input("Logo (URL)", "logoUrl")}
        <div className="grid grid-cols-2 gap-3">
          {input("Cor principal", "primaryColor")}
          {input("Cor secundária", "secondaryColor")}
        </div>
      </Card>

      <Card className="grid gap-3 md:grid-cols-2">
        <h2 className="font-bold md:col-span-2">Contrato FGA</h2>
        <Field label="Situação">
          <Select options={Object.fromEntries(Object.entries(LIFECYCLE).map(([k, v]) => [k, v.label]))} value={form.lifecycleStatus} onChange={set("lifecycleStatus")} />
        </Field>
        {input("Mensalidade (R$)", "monthly")}
        {input("Implantação (R$)", "setup")}
        {input("Dia de vencimento", "billingDay")}
        {input("Fim do piloto", "pilotEndsAt", "date")}
        <Field label="Notas" className="md:col-span-2">
          <textarea className={inputClass} rows={3} value={form.lifecycleNotes} onChange={set("lifecycleNotes")} />
        </Field>
      </Card>

      <Btn onClick={save} loading={busy} disabled={!changed.length}>Salvar</Btn>

      <Card className="space-y-2">
        <h2 className="font-bold">Onboarding</h2>
        <AcademyChecklist organizationId={a.id} />
      </Card>

      <Card className="space-y-2">
        <h2 className="font-bold">Faturas FGA</h2>
        {a.invoices.length === 0 && <p className="text-sm text-muted-foreground">Nenhuma fatura.</p>}
        {a.invoices.map((i) => (
          <div key={i._id} className="flex items-center justify-between gap-2 border-t border-border pt-2 text-sm">
            <span>{i.invoiceType === "setup" ? "Implantação" : i.referenceMonth || "Mensalidade"} · vence {date(i.dueDate)}</span>
            <span className="flex items-center gap-2">
              {money(i.amount)}
              <Pill color={i.status === "paid" ? "#10B981" : "#F59E0B"}>{INVOICE[i.status] ?? i.status}</Pill>
            </span>
          </div>
        ))}
      </Card>
    </>
  );
}
