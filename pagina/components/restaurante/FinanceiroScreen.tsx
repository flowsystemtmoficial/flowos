"use client";

// Contas a pagar, lançamentos, fiado, acerto de garçons e os cadastros financeiros.
import { useState } from "react";
import { Btn, Page, Pill, QueryState, Select } from "@/components/imobgrowth/app/ui";
import { mutate } from "@/lib/restaurante/api";
import { day, money, today } from "@/lib/restaurante/format";
import {
  Crud, FormModal, Period, Stats, Table, Tabs, toOptions, toValues, useAction, useGrill, type FieldDef, type Range, type Values,
} from "./kit";

type Named = { _id: string; name: string };
type Account = Named & { icon: string; balance: number; isDefault?: boolean };
type Category = Named & { type: "receita" | "despesa"; dreGroup?: string | null; color?: string; parentId?: string | null };
type Payable = { _id: string; description: string; supplierId?: string; supplierName?: string; category?: string; amount: number | string; remaining: number; dueDate: string; notes?: string; status: string };
type Entry = { id: string; type: "income" | "expense"; amount: number; description: string; category: string; dueDay: string; paid: boolean; bankAccountId: string; bankAccountName: string; paymentMethod: string; supplierName: string; isTransfer: boolean };
type Method = Named & { type: string; active: boolean; feePercent?: number | string; receiveDays?: number; bankAccountId?: string | null; allowsChange?: boolean };
type Receivable = { _id: string; customerId?: string; customerName?: string; amount: number | string; amountPaid: number | string; createdAt?: number };

const STATUS_COLOR: Record<string, string> = { pago: "#22c55e", vencido: "#ef4444", aberto: "#eab308" };

function Payables() {
  const [status, setStatus] = useState("aberto");
  const suppliers = useGrill<Named[]>("grill:suppliers:list");
  const { run } = useAction();
  const [paying, setPaying] = useState<Payable | null>(null);
  const payFields: FieldDef[] = [
    { key: "amount", label: "Valor pago", type: "money", required: true },
    { key: "fromCaixa", label: "Saiu do dinheiro do caixa (precisa de caixa aberto)", type: "checkbox", full: true },
  ];
  const fields: FieldDef[] = [
    { key: "description", label: "Descrição", required: true, full: true },
    { key: "amount", label: "Valor", type: "money", required: true },
    { key: "dueDate", label: "Vencimento", type: "date", required: true },
    { key: "supplierId", label: "Fornecedor", type: "select", options: toOptions(suppliers.data, (s) => s._id, (s) => s.name) },
    { key: "category", label: "Categoria" },
    { key: "notes", label: "Observações", type: "textarea", full: true },
  ];
  return (
    <div className="space-y-3">
      <Select className="max-w-48" value={status} onChange={(e) => setStatus(e.target.value)}
        options={{ aberto: "Em aberto", vencido: "Vencidas", pago: "Pagas", todos: "Todas" }} />
      <Crud<Payable>
        list="grill:payables:list" args={{ status }} addLabel="Nova conta" fields={fields} defaults={{ dueDate: today() }}
        columns={[
          { label: "Descrição", render: (p) => p.description },
          { label: "Fornecedor", render: (p) => p.supplierName || "—" },
          { label: "Vencimento", render: (p) => day(p.dueDate) },
          { label: "Falta pagar", right: true, render: (p) => money(p.remaining) },
          { label: "Situação", render: (p) => <Pill color={STATUS_COLOR[p.status]}>{p.status}</Pill> },
        ]}
        name={(p) => p.description}
        create={(v) => mutate("grill:payables:create", v)}
        update={(p, v) => mutate("grill:payables:update", { id: p._id, ...v })}
        remove={(p) => mutate("grill:payables:remove", { id: p._id })}
        actions={(p) => p.remaining > 0 && <Btn variant="ghost" onClick={() => setPaying(p)}>Pagar</Btn>}
      />
      {paying && (
        <FormModal title={`Pagar ${paying.description}`} fields={payFields} initial={toValues(payFields, { amount: paying.remaining })}
          saveLabel="Registrar pagamento" onClose={() => setPaying(null)}
          onSave={(v) => run(() => mutate("grill:payables:pay", { id: paying._id, amount: Number(v.amount), fromCaixa: v.fromCaixa }), "Pagamento registrado")} />
      )}
    </div>
  );
}

function Ledger({ range }: { range: Range }) {
  const q = useGrill<{ income: number; expense: number; balance: number; entries: Entry[] }>("grill:ledger:list", range);
  const accounts = useGrill<Account[]>("grill:bankAccounts:list");
  const categories = useGrill<Category[]>("grill:financeCategories:list");
  const { run } = useAction();
  const [editing, setEditing] = useState<Entry | "new" | null>(null);
  const [transfer, setTransfer] = useState(false);
  const accountOptions = toOptions(accounts.data, (a) => a._id, (a) => a.name);
  const fields: FieldDef[] = [
    { key: "type", label: "Tipo", type: "select", required: true, options: { expense: "Despesa", income: "Receita" } },
    { key: "amount", label: "Valor", type: "money", required: true },
    { key: "description", label: "Descrição", required: true, full: true },
    { key: "category", label: "Categoria", type: "select", options: toOptions(categories.data, (c) => c.name, (c) => c.name) },
    { key: "bankAccountId", label: "Conta", type: "select", options: accountOptions },
    { key: "dueDate", label: "Data de vencimento", type: "date", required: true },
    { key: "paymentMethod", label: "Forma de pagamento" },
    { key: "supplierName", label: "Fornecedor" },
    { key: "paid", label: "Já foi pago/recebido", type: "checkbox" },
  ];
  const transferFields: FieldDef[] = [
    { key: "fromAccountId", label: "Sai de", type: "select", required: true, options: accountOptions },
    { key: "toAccountId", label: "Entra em", type: "select", required: true, options: accountOptions },
    { key: "amount", label: "Valor", type: "money", required: true },
    { key: "date", label: "Data", type: "date", required: true },
    { key: "description", label: "Descrição", full: true },
  ];
  const save = (v: Values) => {
    const args = { ...v, amount: Number(v.amount), date: v.dueDate, paidDate: v.paid ? v.dueDate : "" };
    return run(() => (editing === "new" ? mutate("grill:ledger:create", args) : mutate("grill:ledger:update", { id: (editing as Entry).id, ...args })));
  };
  return (
    <div className="space-y-3">
      <QueryState q={q} />
      {q.data && (
        <>
          <Stats items={[["Receitas", money(q.data.income)], ["Despesas", money(q.data.expense)], ["Saldo", money(q.data.balance)]]} />
          <div className="flex justify-end gap-2">
            <Btn variant="ghost" onClick={() => setTransfer(true)}>Transferir entre contas</Btn>
            <Btn onClick={() => setEditing("new")}>Novo lançamento</Btn>
          </div>
          <Table rows={q.data.entries} columns={[
            { label: "Data", render: (e) => day(e.dueDay) },
            { label: "Descrição", render: (e) => e.description },
            { label: "Categoria", render: (e) => e.category || "—" },
            { label: "Conta", render: (e) => e.bankAccountName || "—" },
            { label: "Valor", right: true, render: (e) => <span className={e.type === "income" ? "text-green-500" : "text-red-500"}>{money(e.amount)}</span> },
            { label: "Situação", render: (e) => (e.paid ? <Pill color="#22c55e">Pago</Pill> : <Pill color="#eab308">Pendente</Pill>) },
          ]} actions={(e) => (
            <>
              {!e.isTransfer && (
                <>
                  <Btn variant="ghost" onClick={() => run(() => mutate("grill:ledger:setPaid", {
                    id: e.id, paid: !e.paid, paidDate: today(), bankAccountId: e.bankAccountId, paymentMethod: e.paymentMethod,
                  }))}>{e.paid ? "Reabrir" : "Baixar"}</Btn>
                  <Btn variant="ghost" onClick={() => setEditing(e)}>Editar</Btn>
                </>
              )}
              <Btn variant="danger" onClick={() => window.confirm(`Remover ${e.description || "o lançamento"}?`) && run(() => mutate("grill:ledger:remove", { id: e.id }), "Removido")}>Remover</Btn>
            </>
          )} />
        </>
      )}
      {editing && (
        <FormModal wide title={editing === "new" ? "Novo lançamento" : "Editar lançamento"} fields={fields}
          initial={toValues(fields, editing === "new" ? undefined : { ...editing, dueDate: editing.dueDay }, { type: "expense", dueDate: today(), paid: true })}
          onClose={() => setEditing(null)} onSave={save} />
      )}
      {transfer && (
        <FormModal title="Transferir entre contas" fields={transferFields} initial={toValues(transferFields, undefined, { date: today() })}
          onClose={() => setTransfer(false)} onSave={(v) => run(() => mutate("grill:ledger:transfer", { ...v, amount: Number(v.amount) }), "Transferido")} />
      )}
    </div>
  );
}

function Credit() {
  const q = useGrill<Receivable[]>("grill:accountsReceivable:list");
  const customers = useGrill<Named[]>("grill:customers:list");
  const methods = useGrill<Method[]>("grill:paymentMethods:list");
  const { run } = useAction();
  const [paying, setPaying] = useState<Receivable | null>(null);
  const who = (r: Receivable) => customers.data?.find((c) => c._id === r.customerId)?.name ?? r.customerName ?? "Cliente não identificado";
  const owes = (r: Receivable) => Number(r.amount) - Number(r.amountPaid || 0);
  const fields: FieldDef[] = [
    { key: "amount", label: "Valor recebido", type: "money", required: true },
    {
      key: "paymentMethodName", label: "Forma de pagamento", type: "select", required: true,
      options: toOptions(methods.data?.filter((m) => m.active && m.type !== "credit_account"), (m) => m.name, (m) => m.name),
    },
  ];
  return (
    <div className="space-y-3">
      <QueryState q={q} />
      {q.data && (
        <>
          <Stats items={[["Total a receber", money(q.data.reduce((a, r) => a + owes(r), 0))], ["Contas em aberto", q.data.length]]} />
          <Table rows={q.data} empty="Ninguém devendo." columns={[
            { label: "Cliente", render: who },
            { label: "Compra", render: (r) => (r.createdAt ? new Date(r.createdAt).toLocaleDateString("pt-BR") : "—") },
            { label: "Valor", right: true, render: (r) => money(r.amount) },
            { label: "Falta", right: true, render: (r) => money(owes(r)) },
          ]} actions={(r) => <Btn variant="ghost" onClick={() => setPaying(r)}>Receber</Btn>} />
        </>
      )}
      {paying && (
        <FormModal title={`Receber de ${who(paying)}`} fields={fields} initial={toValues(fields, { amount: owes(paying) })}
          onClose={() => setPaying(null)}
          onSave={(v) => run(() => mutate("grill:accountsReceivable:pay", { id: paying._id, amount: Number(v.amount), paymentMethodName: v.paymentMethodName }), "Recebido")} />
      )}
    </div>
  );
}

function Waiters({ range }: { range: Range }) {
  const q = useGrill<{ waiter: string; salesCount: number; total: number; paid: number; balance: number }[]>("grill:waiterSettlement:summary", range);
  const { run } = useAction();
  return (
    <div className="space-y-3">
      <p className="text-sm text-muted-foreground">Taxa de serviço por garçom. O pagamento sai do caixa aberto.</p>
      <QueryState q={q} />
      {q.data && (
        <Table rows={q.data} empty="Sem vendas com garçom no período." columns={[
          { label: "Garçom", render: (w) => w.waiter },
          { label: "Vendas", right: true, render: (w) => w.salesCount },
          { label: "Taxa de serviço", right: true, render: (w) => money(w.total) },
          { label: "Já pago", right: true, render: (w) => money(w.paid) },
          { label: "A pagar", right: true, render: (w) => money(w.balance) },
        ]} actions={(w) => w.balance > 0 && (
          <Btn variant="ghost" onClick={() => window.confirm(`Pagar ${money(w.balance)} a ${w.waiter}?`)
            && run(() => mutate("grill:waiterSettlement:settle", { ...range, waiter: w.waiter }), "Acerto registrado")}>Acertar</Btn>
        )} />
      )}
    </div>
  );
}

function Suppliers() {
  const fields: FieldDef[] = [
    { key: "name", label: "Nome", required: true, full: true },
    { key: "document", label: "CPF/CNPJ" },
    { key: "phone", label: "Telefone" },
    { key: "email", label: "E-mail" },
    { key: "contact", label: "Contato" },
    { key: "notes", label: "Observações", type: "textarea", full: true },
  ];
  return (
    <Crud<Named & { phone?: string; contact?: string }>
      list="grill:suppliers:list" addLabel="Novo fornecedor" fields={fields} name={(s) => s.name}
      columns={[
        { label: "Fornecedor", render: (s) => s.name },
        { label: "Contato", render: (s) => s.contact || "—" },
        { label: "Telefone", render: (s) => s.phone || "—" },
      ]}
      create={(v) => mutate("grill:suppliers:create", v)}
      update={(s, v) => mutate("grill:suppliers:update", { id: s._id, ...v })}
      remove={(s) => mutate("grill:suppliers:remove", { id: s._id })}
    />
  );
}

function Accounts() {
  return (
    <Crud<Account>
      list="grill:bankAccounts:list" addLabel="Nova conta" name={(a) => a.name} defaults={{ icon: "banco" }}
      fields={[
        { key: "name", label: "Nome", required: true },
        { key: "icon", label: "Tipo", type: "select", required: true, options: { cofre: "Cofre", banco: "Banco", carteira: "Carteira", cartao: "Cartão" } },
      ]}
      columns={[{ label: "Conta", render: (a) => a.name }, { label: "Saldo", right: true, render: (a) => money(a.balance) }]}
      create={(v) => mutate("grill:bankAccounts:create", v)}
      update={(a, v) => mutate("grill:bankAccounts:update", { id: a._id, ...v })}
      remove={(a) => mutate("grill:bankAccounts:remove", { id: a._id })}
    />
  );
}

const DRE_GROUPS = {
  operacional: "Receita operacional", impostos: "Impostos", custo_vendas: "Custo de vendas", administrativas: "Despesas administrativas",
  financeiras: "Despesas financeiras", nao_operacional: "Não operacional", ir: "Imposto de renda", pro_labore: "Pró-labore", ignorar: "Fora do DRE",
};

function Categories() {
  return (
    <Crud<Category>
      list="grill:financeCategories:list" addLabel="Nova categoria" name={(c) => c.name} defaults={{ type: "despesa" }}
      fields={[
        { key: "name", label: "Nome", required: true },
        { key: "type", label: "Tipo", type: "select", required: true, options: { despesa: "Despesa", receita: "Receita" } },
        { key: "dreGroup", label: "Linha no DRE", type: "select", options: DRE_GROUPS },
      ]}
      columns={[
        { label: "Categoria", render: (c) => (c.parentId ? <span className="pl-4">{c.name}</span> : c.name) },
        { label: "Tipo", render: (c) => (c.type === "receita" ? "Receita" : "Despesa") },
        { label: "DRE", render: (c) => (c.dreGroup ? DRE_GROUPS[c.dreGroup as keyof typeof DRE_GROUPS] : "Padrão") },
      ]}
      create={(v) => mutate("grill:financeCategories:create", v)}
      update={(c, v) => mutate("grill:financeCategories:update", { id: c._id, ...v, parentId: c.parentId ?? "" })}
      remove={(c) => mutate("grill:financeCategories:remove", { id: c._id })}
    />
  );
}

const METHOD_TYPES = { cash: "Dinheiro", pix: "Pix", debit: "Débito", credit: "Crédito", credit_account: "Fiado", voucher: "Vale", other: "Outro" };

function Methods() {
  const accounts = useGrill<Account[]>("grill:bankAccounts:list");
  const args = (v: Values) => ({ ...v, feePercent: Number(v.feePercent) || 0, receiveDays: Number(v.receiveDays) || 0 });
  return (
    <Crud<Method>
      list="grill:paymentMethods:list" addLabel="Nova forma" name={(m) => m.name} defaults={{ type: "other", active: true }}
      fields={[
        { key: "name", label: "Nome", required: true },
        { key: "type", label: "Tipo", type: "select", required: true, options: METHOD_TYPES },
        { key: "feePercent", label: "Taxa (%)", type: "number" },
        { key: "receiveDays", label: "Dias para receber", type: "number" },
        { key: "bankAccountId", label: "Cai na conta", type: "select", options: toOptions(accounts.data, (a) => a._id, (a) => a.name) },
        { key: "allowsChange", label: "Permite troco", type: "checkbox" },
        { key: "active", label: "Ativa", type: "checkbox" },
      ]}
      columns={[
        { label: "Forma", render: (m) => m.name },
        { label: "Tipo", render: (m) => METHOD_TYPES[m.type as keyof typeof METHOD_TYPES] ?? m.type },
        { label: "Taxa", right: true, render: (m) => `${Number(m.feePercent) || 0}%` },
        { label: "Situação", render: (m) => (m.active ? <Pill color="#22c55e">Ativa</Pill> : <Pill>Inativa</Pill>) },
      ]}
      create={(v) => mutate("grill:paymentMethods:create", args(v))}
      update={(m, v) => mutate("grill:paymentMethods:update", { id: m._id, ...args(v) })}
      remove={(m) => mutate("grill:paymentMethods:remove", { id: m._id })}
    />
  );
}

export default function FinanceiroScreen() {
  return (
    <Page title="Financeiro">
      <Tabs tabs={[
        { label: "Contas a pagar", content: () => <Payables /> },
        { label: "Lançamentos", content: () => <Period>{(r) => <Ledger range={r} />}</Period> },
        { label: "Fiado", content: () => <Credit /> },
        { label: "Acerto de garçons", content: () => <Period>{(r) => <Waiters range={r} />}</Period> },
        { label: "Fornecedores", content: () => <Suppliers /> },
        { label: "Contas bancárias", content: () => <Accounts /> },
        { label: "Categorias", content: () => <Categories /> },
        { label: "Formas de pagamento", content: () => <Methods /> },
      ]} />
    </Page>
  );
}
