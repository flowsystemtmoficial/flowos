"use client";

import { Check } from "lucide-react";
import { toast } from "sonner";
import { useState } from "react";
import { useAction, useImob, useTenant } from "@/lib/imob-app/queries";
import { brl, dateOnly } from "@/lib/imob-app/types";
import { Btn, Card, Empty, Page, Pill, QueryState, copy } from "./ui";

type SitePlan = { id: string; name: string; audience?: string; monthlyPrice: number; items?: Record<string, boolean | string> };
type Plan = {
  planName?: string | null; monthlyFee: number | string; paymentStatus: string; startedAt?: string | null; trialEndsAt?: string | null;
  plan: SitePlan | null; otherPlans: SitePlan[]; rows: { id: string; label: string }[];
  addons: { id: string; label: string; description?: string; price: number; billing: string }[];
};
type Invoices = {
  invoices: { _id: string; referenceMonth: string; amount: number | string; dueDate: string; status: string }[];
  nextCharge: { referenceMonth: string; dueDate: string; payable: boolean };
};
type Pix = { payable: boolean; amount: number; dueDate: string; pixCode?: string; pixQrBase64?: string };

const PAYMENT: Record<string, [string, string]> = {
  em_dia: ["Em dia", "#34D399"], atrasado: ["Atrasado", "#F87171"], cortesia: ["Cortesia", "#38BDF8"], cancelado: ["Cancelado", "#94A3B8"],
};

export default function PlanScreen() {
  const manager = !!useTenant().data?.isManager;
  const plan = useImob<Plan>("getMyPlan", {}, { enabled: manager });
  const invoices = useImob<Invoices>("getMyInvoices", {}, { enabled: manager });
  const { busy, save } = useAction();
  const [pix, setPix] = useState<Pix | null>(null);
  if (!manager) return <Page title="Meu plano"><Empty>Só o gestor da imobiliária vê o plano.</Empty></Page>;
  const p = plan.data;
  const [label, color] = PAYMENT[p?.paymentStatus ?? "em_dia"] ?? PAYMENT.em_dia;

  return (
    <Page title="Meu plano">
      <QueryState q={plan} />
      {p && (
        <div className="grid gap-4 lg:grid-cols-2">
          <Card className="space-y-2">
            <div className="flex items-center justify-between">
              <p className="text-lg font-bold">{p.plan?.name ?? p.planName ?? "Plano ainda não definido"}</p>
              <Pill color={color}>{label}</Pill>
            </div>
            <p className="text-2xl font-bold">{p.paymentStatus === "cortesia" ? "Cortesia" : `${brl(p.monthlyFee)}/mês`}</p>
            {p.startedAt && <p className="text-sm text-muted-foreground">Desde {dateOnly(p.startedAt)}</p>}
            {p.trialEndsAt && <p className="text-sm text-muted-foreground">Teste grátis até {dateOnly(p.trialEndsAt)}</p>}
            {invoices.data?.nextCharge.payable && (
              <div className="space-y-2 border-t border-border pt-3">
                <p className="text-sm">Próximo vencimento: {dateOnly(invoices.data.nextCharge.dueDate)}</p>
                <Btn loading={busy} onClick={async () => { const out = await save<Pix>("createMyPix"); if (out) setPix(out); }}>Pagar com PIX</Btn>
              </div>
            )}
            {pix?.payable && (
              <div className="space-y-2">
                <p className="text-sm font-semibold">{brl(pix.amount)} · vence {dateOnly(pix.dueDate)}</p>
                {/* eslint-disable-next-line @next/next/no-img-element */}
                {pix.pixQrBase64 && <img src={`data:image/png;base64,${pix.pixQrBase64}`} alt="QR Code do PIX" className="size-48 rounded-lg bg-white p-2" />}
                {pix.pixCode && <Btn variant="ghost" onClick={() => void copy(pix.pixCode!, toast.success)}>Copiar código PIX</Btn>}
                <p className="text-xs text-muted-foreground">Depois de pagar, seu plano é atualizado sozinho em instantes.</p>
              </div>
            )}
          </Card>
          {p.plan && (
            <Card className="space-y-1">
              <p className="text-sm font-semibold">O que está incluso</p>
              {p.rows.filter((r) => p.plan!.items?.[r.id]).map((r) => {
                const v = p.plan!.items![r.id];
                return <p key={r.id} className="flex items-center gap-2 text-sm"><Check className="size-4 text-primary" />{r.label}{typeof v === "string" ? `: ${v}` : ""}</p>;
              })}
            </Card>
          )}
          {!!invoices.data?.invoices.length && (
            <Card className="space-y-2">
              <p className="text-sm font-semibold">Faturas</p>
              {invoices.data.invoices.map((i) => (
                <div key={i._id} className="flex justify-between text-sm">
                  <span>{i.referenceMonth}</span><span>{brl(i.amount)}</span>
                  <span className="text-muted-foreground">{i.status === "paid" ? "Paga" : `Vence ${dateOnly(i.dueDate)}`}</span>
                </div>
              ))}
            </Card>
          )}
          {(p.otherPlans.length > 0 || p.addons.length > 0) && (
            <Card className="space-y-2">
              <p className="text-sm font-semibold">Outros planos e adicionais</p>
              {p.otherPlans.map((o) => <p key={o.id} className="flex justify-between text-sm"><span>{o.name}</span><span>{brl(o.monthlyPrice)}/mês</span></p>)}
              {p.addons.map((a) => <p key={a.id} className="flex justify-between text-sm"><span>+ {a.label}</span><span>{a.billing === "consulta" ? "sob consulta" : `${brl(a.price)}${a.billing === "mensal" ? "/mês" : ""}`}</span></p>)}
            </Card>
          )}
        </div>
      )}
    </Page>
  );
}
