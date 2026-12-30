"use client";

// Plano do FightGrowth, uso das vagas, faturas e troca de senha.
import Link from "next/link";
import { useState } from "react";
import { toast } from "sonner";
import { Btn, Card, Modal, Page, Pill, QueryState } from "@/components/imobgrowth/app/ui";
import { cents, date } from "@/lib/academia/format";
import { Stats, Table, useFit } from "./kit";

type Invoice = {
  _id: string; amountCents: number; status: string; description: string; dueDate: number | null;
  mercadopagoQrCode: string | null; mercadopagoQrCodeBase64: string | null;
};
type MyPlan = {
  planInfo: { name: string; amountCents: number };
  usage: { activeStudents: number; instructors: number; maxStudents: number | null; maxInstructors: number | null };
  pendingInvoices: Invoice[];
  paymentHistory: Invoice[];
};

const INVOICE_STATUS: Record<string, string> = { paid: "Paga", pending: "Pendente", cancelled: "Cancelada" };
const limit = (used: number, max: number | null) => (max === null ? `${used}` : `${used} de ${max}`);

export default function ContaScreen() {
  const q = useFit<MyPlan>("platformSubscription:getMyPlan");
  const [pix, setPix] = useState<Invoice | null>(null);
  const plan = q.data;
  return (
    <Page title="Plano" subtitle="Sua assinatura do FightGrowth">
      <QueryState q={q} />
      {plan && (
        <>
          <Stats items={[
            ["Plano", plan.planInfo.name],
            ["Valor mensal", cents(plan.planInfo.amountCents)],
            ["Alunos ativos", limit(plan.usage.activeStudents, plan.usage.maxStudents)],
            ["Instrutores", limit(plan.usage.instructors, plan.usage.maxInstructors)],
          ]} />
          <Table rows={[...plan.pendingInvoices, ...plan.paymentHistory]} empty="Nenhuma fatura." columns={[
            { label: "Descrição", render: (i) => i.description },
            { label: "Vencimento", render: (i) => date(i.dueDate) },
            { label: "Valor", right: true, render: (i) => cents(i.amountCents) },
            { label: "Situação", render: (i) => <Pill>{INVOICE_STATUS[i.status] ?? i.status}</Pill> },
          ]} actions={(i) => i.status === "pending" && i.mercadopagoQrCode && <Btn variant="ghost" onClick={() => setPix(i)}>Ver Pix</Btn>} />
        </>
      )}
      <Card className="flex flex-wrap items-center justify-between gap-2">
        <p className="text-sm">Senha de acesso ao painel e ao app.</p>
        <Link href="/painel-academia/senha" className="text-sm font-semibold text-primary">Trocar senha</Link>
      </Card>
      {pix && (
        <Modal open onClose={() => setPix(null)} title={`Pix de ${cents(pix.amountCents)}`}>
          {/* eslint-disable-next-line @next/next/no-img-element */}
          {pix.mercadopagoQrCodeBase64 && <img src={`data:image/png;base64,${pix.mercadopagoQrCodeBase64}`} alt="QR Code Pix" className="mx-auto size-56 rounded-lg bg-white p-2" />}
          <p className="break-all rounded-lg bg-muted p-2 text-xs">{pix.mercadopagoQrCode}</p>
          <Btn onClick={() => navigator.clipboard.writeText(pix.mercadopagoQrCode ?? "").then(() => toast.success("Código copiado"))}>Copiar código Pix</Btn>
        </Modal>
      )}
    </Page>
  );
}
