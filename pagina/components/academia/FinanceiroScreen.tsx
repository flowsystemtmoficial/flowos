"use client";

// Resultado do mês e cobranças atrasadas.
import { useState } from "react";
import { Btn, Field, inputClass, Modal, Page, QueryState, Select } from "@/components/imobgrowth/app/ui";
import { mutate } from "@/lib/academia/api";
import { day, money, thisMonth } from "@/lib/academia/format";
import { Stats, Table, useAction, useFit } from "./kit";

export type Report = {
  summary: { receivedRevenue: number; averageTicket: number };
  funnel: { expected: number };
  history: { label: string; total: number }[];
};
export type Late = { _id: string; name: string; latePayment: { expectedAmount: number; dueDate: string }; paymentId?: string };

const METHODS = { pix: "Pix", cash: "Dinheiro", card: "Cartão", other: "Outro" };

/** Dar baixa usa `payments:markAsPaid`, que grava a data e gera a próxima mensalidade. */
function ReceiveModal({ row, onClose }: { row: Late; onClose: () => void }) {
  const [amount, setAmount] = useState(String(row.latePayment.expectedAmount));
  const [method, setMethod] = useState("pix");
  const { busy, run } = useAction();
  return (
    <Modal open onClose={onClose} title={`Receber de ${row.name}`}>
      <form className="space-y-3" onSubmit={async (e) => {
        e.preventDefault();
        const ok = await run(() => mutate("payments:markAsPaid", { id: row.paymentId, paidAmount: Number(amount), paymentMethod: method }), "Pagamento registrado");
        if (ok) onClose();
      }}>
        <Field label="Valor recebido (R$)"><input className={inputClass} type="number" min="0" step="0.01" required value={amount} onChange={(e) => setAmount(e.target.value)} /></Field>
        <Field label="Forma de pagamento"><Select options={METHODS} value={method} onChange={(e) => setMethod(e.target.value)} /></Field>
        <div className="flex justify-end gap-2">
          <Btn variant="ghost" onClick={onClose}>Cancelar</Btn>
          <Btn type="submit" loading={busy}>Dar baixa</Btn>
        </div>
      </form>
    </Modal>
  );
}

/** `dueDate` chega como `YYYY-MM-DD`, ou `--` quando a cobrança não tem data. */
function EditModal({ row, onClose }: { row: Late; onClose: () => void }) {
  const [amount, setAmount] = useState(String(row.latePayment.expectedAmount));
  const [due, setDue] = useState(row.latePayment.dueDate === "--" ? "" : row.latePayment.dueDate);
  const { busy, run } = useAction();
  return (
    <Modal open onClose={onClose} title={`Cobrança de ${row.name}`}>
      <form className="space-y-3" onSubmit={async (e) => {
        e.preventDefault();
        const ok = await run(() => mutate("payments:updatePayment", { id: row.paymentId, expectedAmount: Number(amount), dueDate: due }));
        if (ok) onClose();
      }}>
        <Field label="Valor (R$)"><input className={inputClass} type="number" min="0" step="0.01" required value={amount} onChange={(e) => setAmount(e.target.value)} /></Field>
        <Field label="Vencimento"><input className={inputClass} type="date" required value={due} onChange={(e) => setDue(e.target.value)} /></Field>
        <div className="flex justify-end gap-2">
          <Btn variant="ghost" onClick={onClose}>Cancelar</Btn>
          <Btn type="submit" loading={busy}>Salvar</Btn>
        </div>
      </form>
    </Modal>
  );
}

export default function FinanceiroScreen() {
  const [month, setMonth] = useState(thisMonth);
  const report = useFit<Report>("payments:getFinancialReport", { referenceMonth: month });
  const late = useFit<Late[]>("members:listLateWithPayments");
  const [modal, setModal] = useState<{ row: Late; kind: "receive" | "edit" } | null>(null);
  const close = () => setModal(null);

  return (
    <Page title="Financeiro">
      <Field label="Mês" className="max-w-48">
        <input type="month" className={inputClass} value={month} onChange={(e) => e.target.value && setMonth(e.target.value)} />
      </Field>
      <QueryState q={report} />
      {report.data && (
        <>
          <Stats items={[
            ["Recebido", money(report.data.summary.receivedRevenue)],
            ["Previsto (pago + a vencer)", money(report.data.funnel.expected)],
            ["Ticket médio", money(report.data.summary.averageTicket)],
          ]} />
          <Table rows={report.data.history} columns={[
            { label: "Mês", render: (h) => h.label },
            { label: "Recebido", right: true, render: (h) => money(h.total) },
          ]} />
        </>
      )}
      <h2 className="text-lg font-semibold">Cobranças atrasadas</h2>
      <QueryState q={late} />
      {late.data && (
        <Table rows={late.data} empty="Ninguém em atraso." columns={[
          { label: "Aluno", render: (m) => m.name },
          { label: "Vencimento", render: (m) => day(m.latePayment.dueDate === "--" ? null : m.latePayment.dueDate) },
          { label: "Valor", right: true, render: (m) => money(m.latePayment.expectedAmount) },
        ]} actions={(m) => m.paymentId && (
          <>
            <Btn onClick={() => setModal({ row: m, kind: "receive" })}>Receber</Btn>
            <Btn variant="ghost" onClick={() => setModal({ row: m, kind: "edit" })}>Editar</Btn>
          </>
        )} />
      )}
      {modal?.kind === "receive" && <ReceiveModal row={modal.row} onClose={close} />}
      {modal?.kind === "edit" && <EditModal row={modal.row} onClose={close} />}
    </Page>
  );
}
