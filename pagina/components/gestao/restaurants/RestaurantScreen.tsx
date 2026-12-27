"use client";

import Link from "next/link";
import { useState } from "react";
import { Btn, Card, Field, Page, QueryState, Select, inputClass } from "@/components/imobgrowth/app/ui";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { money, whatsappUrl } from "@/lib/gestao/tenants";
import { Kpi } from "../parts";
import { ScreenAccessModal } from "../ScreenAccessModal";
import { PLAN_NAMES, day, useRestaurant, type RestaurantDetail } from "./data";

const formOf = (r: RestaurantDetail) => ({
  name: r.nome ?? "",
  appName: r.appName ?? "",
  city: r.city,
  whatsapp: r.whatsapp,
  logoUrl: r.logoUrl,
  primaryColor: r.primaryColor,
  secondaryColor: r.secondaryColor,
  status: r.status,
  plan: r.planEnum,
  accessUntil: r.acessoAte ? new Date(r.acessoAte).toLocaleDateString("sv-SE") : "",
  monthlyFee: r.billing.monthlyFee?.toString() ?? "",
  setupFee: r.billing.setupFee?.toString() ?? "",
  billingDay: r.billing.billingDay?.toString() ?? "",
  paymentStatus: r.billing.paymentOverride ?? "auto",
  billingNotes: r.billing.notes,
});

type Form = ReturnType<typeof formOf>;

export function RestaurantScreen({ slug }: { slug: string }) {
  const q = useRestaurant(slug);
  return (
    <Page title={q.data?.nome ?? "Restaurante"} actions={<Link href="/gestao/clientes"><Btn variant="ghost">Voltar</Btn></Link>}>
      <QueryState q={q} />
      {/* A chave recomeça o formulário quando o servidor devolve outros valores. */}
      {q.data && <Editor key={JSON.stringify(formOf(q.data))} r={q.data} reload={() => void q.refetch()} />}
    </Page>
  );
}

function Editor({ r, reload }: { r: RestaurantDetail; reload: () => void }) {
  const [initial] = useState(() => formOf(r));
  const [form, setForm] = useState(initial);
  const [password, setPassword] = useState<{ email: string; tempPassword: string } | null>(null);
  const [screens, setScreens] = useState(false);
  const { busy, run } = useAction();

  // Só vai o que mudou: plano e acesso exigem um usuário dono no restaurante.
  const changed = (Object.keys(form) as (keyof Form)[]).filter((k) => form[k] !== initial[k]);
  const save = () =>
    void run(async () => {
      const patch: Record<string, string> = Object.fromEntries(changed.map((k) => [k, form[k]]));
      if (patch.accessUntil) patch.accessUntil = new Date(`${patch.accessUntil}T23:59:59`).toISOString();
      await mutate("grill:adminUpdateRestaurant", { slug: r.slug, ...patch });
      reload();
    }, "Restaurante salvo.");

  const reset = () => {
    if (!window.confirm(`Gerar uma senha temporária para ${r.nome}? A senha atual deixa de funcionar.`)) return;
    void run(async () => setPassword(await mutate<{ email: string; tempPassword: string }>("grill:adminResetPassword", { slug: r.slug })), "Senha gerada.");
  };

  const set = (k: keyof Form) => (e: { target: { value: string } }) => setForm({ ...form, [k]: e.target.value });
  const input = (label: string, k: keyof Form, type = "text") => (
    <Field label={label}>
      <input className={inputClass} type={type} value={form[k]} onChange={set(k)} />
    </Field>
  );
  const whatsapp = whatsappUrl(r.whatsapp);

  return (
    <>
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        <Kpi label="Vendas em 30 dias" value={r.vendas30d ?? 0} hint={money(r.receita30d ?? 0)} />
        <Kpi label="Ticket médio" value={money(r.ticketMedio ?? 0)} />
        <Kpi label="Última venda" value={day(r.ultimaVenda)} hint={`PDV visto em ${day(r.pdvVistoEm)}`} />
        <Kpi label="Itens no cardápio" value={r.itensCardapioAtivos ?? 0} hint={`${r.clientesAtivos ?? 0} clientes cadastrados`} />
      </div>

      <div className="flex flex-wrap gap-3 text-sm">
        {whatsapp && <a className="text-primary" href={whatsapp} target="_blank" rel="noreferrer">Chamar no WhatsApp</a>}
        {r.loginEmail && <span className="text-muted-foreground">Login: {r.loginEmail}</span>}
      </div>

      <Card className="grid gap-3 md:grid-cols-2">
        <h2 className="font-bold md:col-span-2">Cadastro e marca</h2>
        {input("Nome", "name")}
        {input("Nome do app", "appName")}
        {input("Cidade", "city")}
        {input("WhatsApp", "whatsapp")}
        {input("Logo (URL)", "logoUrl")}
        <div className="grid grid-cols-2 gap-3">
          {input("Cor principal", "primaryColor")}
          {input("Cor secundária", "secondaryColor")}
        </div>
        <Field label="Status">
          <Select options={{ active: "Ativo", suspended: "Suspenso" }} value={form.status} onChange={set("status")} />
        </Field>
      </Card>

      <Card className="grid gap-3 md:grid-cols-2">
        <h2 className="font-bold md:col-span-2">Plano e cobrança</h2>
        <Field label="Plano">
          <Select options={Object.fromEntries(r.planOptions.map((p) => [p.value, `${PLAN_NAMES[p.key] ?? p.key} · ${money(p.price)}`]))} value={form.plan} onChange={set("plan")} />
        </Field>
        {input("Acesso liberado até", "accessUntil", "date")}
        {input("Mensalidade negociada (vazio = tabela)", "monthlyFee")}
        {input("Implantação", "setupFee")}
        {input("Dia de vencimento", "billingDay")}
        <Field label="Situação de pagamento">
          <Select options={{ auto: "Automática (pelas faturas)", em_dia: "Em dia", atrasado: "Atrasado", teste: "Em teste", expirado: "Teste vencido" }}
            value={form.paymentStatus} onChange={set("paymentStatus")} />
        </Field>
        <Field label="Notas de cobrança" className="md:col-span-2">
          <textarea className={inputClass} rows={3} value={form.billingNotes} onChange={set("billingNotes")} />
        </Field>
      </Card>

      <div className="flex flex-wrap gap-2">
        <Btn onClick={save} loading={busy} disabled={!changed.length}>Salvar</Btn>
        <Btn variant="ghost" onClick={() => setScreens(true)}>Telas do app</Btn>
        <Btn variant="danger" onClick={reset} disabled={busy}>Gerar nova senha</Btn>
      </div>
      {screens && (
        <ScreenAccessModal onClose={() => setScreens(false)}
          target={{ title: `Telas · ${r.nome}`, orgSlug: r.slug, userEmail: "", planId: r.planOptions.find((p) => p.value === r.planEnum)?.key }} />
      )}
      {password && (
        <Card className="text-sm">
          Senha temporária de <b>{password.email}</b>: <code className="select-all font-bold">{password.tempPassword}</code>. Ela não aparece de novo.
        </Card>
      )}
    </>
  );
}
