"use client";

// Plano, faturas do ChefGrowth e chamados de suporte.
import { useState } from "react";
import { Btn, Card, Modal, Page, Pill, QueryState } from "@/components/imobgrowth/app/ui";
import { mutate } from "@/lib/restaurante/api";
import { dateTime, money } from "@/lib/restaurante/format";
import { FormModal, Stats, Table, Tabs, toValues, useAction, useGrill, type FieldDef } from "./kit";

type Invoice = { _id: string; amount: number | string; status: string; dueDate?: number; notes?: string };
type Pix = { qrCode?: string; qrCodeBase64?: string; amount?: number | string };
type Subscription = { isBlocked: boolean; daysOverdue: number; hasPendingInvoice: boolean; expiresAt?: number };
type Ticket = { id: string; subject: string; message: string; status: string; adminReply?: string | null; createdAt: string };

function Plan() {
  const sub = useGrill<Subscription>("grill_billing:getSubscription");
  const invoices = useGrill<Invoice[]>("grill_billing:getInvoices");
  const { busy, run } = useAction();
  const [pix, setPix] = useState<Pix | null>(null);
  // `gt_invoices` é compartilhada entre produtos: só as do GrillFlow entram aqui.
  const rows = (invoices.data ?? []).filter((i) => i.notes?.startsWith("grillflow:"));
  const pay = (invoice: Invoice) =>
    run(async () => setPix(await mutate<Pix>("grill_billing:createPayment", { existingInvoiceId: invoice._id })), "Pix gerado");
  return (
    <div className="space-y-3">
      <QueryState q={sub} />
      {sub.data && (
        <Stats items={[
          ["Situação", sub.data.isBlocked ? "Bloqueado" : sub.data.hasPendingInvoice ? "Fatura em aberto" : "Em dia"],
          ["Dias de atraso", sub.data.daysOverdue],
        ]} />
      )}
      <QueryState q={invoices} />
      {invoices.data && (
        <Table rows={rows} empty="Nenhuma fatura." columns={[
          { label: "Vencimento", render: (i) => (i.dueDate ? new Date(i.dueDate).toLocaleDateString("pt-BR") : "—") },
          { label: "Valor", right: true, render: (i) => money(i.amount) },
          { label: "Situação", render: (i) => (i.status === "paid" ? <Pill color="#22c55e">Paga</Pill> : i.status === "pending" ? <Pill color="#eab308">Pendente</Pill> : <Pill>{i.status}</Pill>) },
        ]} actions={(i) => i.status === "pending" && <Btn variant="ghost" disabled={busy} onClick={() => pay(i)}>Pagar com Pix</Btn>} />
      )}
      {pix && (
        <Modal open onClose={() => setPix(null)} title={`Pix de ${money(pix.amount)}`}>
          {/* eslint-disable-next-line @next/next/no-img-element */}
          {pix.qrCodeBase64 && <img src={`data:image/png;base64,${pix.qrCodeBase64}`} alt="QR Code Pix" className="mx-auto size-56 rounded-lg bg-white p-2" />}
          <p className="break-all rounded-lg bg-muted p-2 text-xs">{pix.qrCode}</p>
          <Btn onClick={() => run(() => navigator.clipboard.writeText(pix.qrCode ?? ""), "Código copiado")}>Copiar código Pix</Btn>
        </Modal>
      )}
    </div>
  );
}

const TICKET_FIELDS: FieldDef[] = [
  { key: "subject", label: "Assunto", required: true, full: true },
  { key: "message", label: "O que está acontecendo?", type: "textarea", required: true, full: true },
];
const TICKET_STATUS: Record<string, string> = { open: "Aberto", answered: "Respondido", closed: "Encerrado" };

function Support() {
  const q = useGrill<Ticket[]>("grill:listMyTickets");
  const { run } = useAction();
  const [creating, setCreating] = useState(false);
  return (
    <div className="space-y-3">
      <div className="flex justify-end"><Btn onClick={() => setCreating(true)}>Abrir chamado</Btn></div>
      <QueryState q={q} />
      {q.data?.length === 0 && <p className="text-sm text-muted-foreground">Nenhum chamado.</p>}
      {q.data?.map((t) => (
        <Card key={t.id} className="space-y-2">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <p className="font-semibold">{t.subject}</p>
            <Pill>{TICKET_STATUS[t.status] ?? t.status}</Pill>
          </div>
          <p className="text-xs text-muted-foreground">{dateTime(t.createdAt)}</p>
          <p className="whitespace-pre-wrap text-sm">{t.message}</p>
          {t.adminReply && <p className="whitespace-pre-wrap rounded-lg bg-muted p-3 text-sm"><b>Suporte:</b> {t.adminReply}</p>}
        </Card>
      ))}
      {creating && (
        <FormModal title="Abrir chamado" fields={TICKET_FIELDS} initial={toValues(TICKET_FIELDS)} saveLabel="Enviar"
          onClose={() => setCreating(false)} onSave={(v) => run(() => mutate("grill:createTicket", v), "Chamado enviado")} />
      )}
    </div>
  );
}

export default function ContaScreen() {
  return (
    <Page title="Plano e suporte">
      <Tabs tabs={[{ label: "Plano e faturas", content: () => <Plan /> }, { label: "Suporte", content: () => <Support /> }]} />
    </Page>
  );
}
