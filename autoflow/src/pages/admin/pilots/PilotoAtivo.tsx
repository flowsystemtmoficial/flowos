import React, { useMemo, useState } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Textarea } from "@/components/ui/textarea";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import {
  Dialog,
  DialogContent,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog";
import { Loader2, ExternalLink, AlertTriangle, Bug, BarChart3, Plus, Calendar } from "lucide-react";
import { formatCurrency } from "@/lib/utils";
import type { Id } from "@convex/_generated/dataModel";
import { useLocation } from "wouter";
import { buildTenantPortalUrl } from "@/lib/urls";
import { adminPath } from "@/lib/urls";

type CtMinimal = {
  _id: Id<"cts">;
  name: string;
  subdomain?: string | undefined;
  pilotEnabled: boolean;
};

export default function PilotoAtivo() {
  const { adminPassword } = useAdminAuth();
  const [, setLocation] = useLocation();
  const cts = useQuery(
    api.cts.listMinimalForAdmin,
    adminPassword ? { adminPassword } : "skip",
  ) as CtMinimal[] | undefined;

  const [ctId, setCtId] = useState<Id<"cts"> | "">("");
  const createCheckin = useMutation(api.pilotWeeklyCheckins.create);
  const [checkinOpen, setCheckinOpen] = useState(false);
  const [checkinForm, setCheckinForm] = useState({
    date: new Date().toISOString().slice(0, 10),
    participants: "",
    usedThisWeek: "",
    whatWorked: "",
    whatBlocked: "",
    mostUsefulPart: "",
    doneOutsideSystem: "",
    bugsReported: "",
    featureRequests: "",
    perceivedFinancialValue: "",
    wouldContinueUsing: "",
    wouldPayAfterPilot: "",
    nextStepAgreed: "",
  });

  const panel = useQuery(
    api.pilotPanel.getPilotActivePanel,
    adminPassword && ctId
      ? { adminPassword, ctId }
      : "skip",
  );

  const ct = useMemo(() => {
    if (!ctId || !cts) return null;
    return cts.find((c) => c._id === ctId) ?? null;
  }, [ctId, cts]);

  if (!adminPassword) return null;
  if (!cts) {
    return (
      <div className="flex items-center justify-center h-[400px]">
        <Loader2 className="w-8 h-8 animate-spin text-primary" />
      </div>
    );
  }

  const publicUrl = ct?.subdomain
    ? buildTenantPortalUrl(ct.subdomain, "/autoatendimento")
    : null;

  return (
    <div className="space-y-6 p-14">
      <div className="flex flex-col gap-2">
        <h1 className="text-3xl font-bold text-white tracking-tight flex items-center gap-3">
          <BarChart3 className="w-8 h-8 text-primary" />
          Piloto Ativo
        </h1>
        <p className="text-[#B8BDC7]">
          Operação real do piloto (somente dados reais + “Não medido ainda” quando não houver tracking).
        </p>
      </div>

      <Card className="bg-card border-card-border rounded-2xl shadow-card">
        <CardHeader className="pb-3">
          <CardTitle className="text-white text-base">Selecionar CT</CardTitle>
        </CardHeader>
        <CardContent className="flex flex-col md:flex-row gap-4 items-start md:items-end">
          <div className="w-full md:max-w-md space-y-2">
            <div className="text-xs font-bold uppercase text-[#6A7180]">CT</div>
            <Select value={ctId} onValueChange={(v) => setCtId(v as any)}>
              <SelectTrigger className="bg-background border-card-border h-11">
                <SelectValue placeholder="Selecione..." />
              </SelectTrigger>
              <SelectContent className="bg-card border-card-border text-white">
                {cts.map((c) => (
                  <SelectItem key={c._id} value={c._id}>
                    {c.name}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          </div>

          {publicUrl && (
            <Button
              variant="outline"
              className="border-card-border"
              onClick={() => window.open(publicUrl, "_blank")}
            >
              Testar link público <ExternalLink className="w-4 h-4 ml-2" />
            </Button>
          )}

          <Dialog open={checkinOpen} onOpenChange={setCheckinOpen}>
            <DialogTrigger asChild>
              <Button
                disabled={!ctId}
                className="bg-primary hover:brightness-110 text-white font-bold"
              >
                Registrar check-in semanal <Plus className="w-4 h-4 ml-2" />
              </Button>
            </DialogTrigger>
            <DialogContent fullscreenMobile className="bg-card border-card-border text-white max-w-3xl rounded-2xl shadow-card">
              <DialogHeader>
                <DialogTitle className="text-xl font-bold flex items-center gap-2">
                  <Calendar className="w-5 h-5 text-primary" />
                  Check-in semanal do piloto
                </DialogTitle>
              </DialogHeader>

              <form
                className="space-y-4 py-2"
                onSubmit={async (e) => {
                  e.preventDefault();
                  if (!adminPassword || !ctId) return;
                  await createCheckin({
                    adminPassword,
                    ctId,
                    date: new Date(checkinForm.date).getTime(),
                    participants: checkinForm.participants.trim() || undefined,
                    usedThisWeek: checkinForm.usedThisWeek.trim() || undefined,
                    whatWorked: checkinForm.whatWorked.trim() || undefined,
                    whatBlocked: checkinForm.whatBlocked.trim() || undefined,
                    mostUsefulPart: checkinForm.mostUsefulPart.trim() || undefined,
                    doneOutsideSystem: checkinForm.doneOutsideSystem.trim() || undefined,
                    bugsReported: checkinForm.bugsReported.trim() || undefined,
                    featureRequests: checkinForm.featureRequests.trim() || undefined,
                    perceivedFinancialValue:
                      checkinForm.perceivedFinancialValue.trim() || undefined,
                    wouldContinueUsing:
                      checkinForm.wouldContinueUsing.trim() || undefined,
                    wouldPayAfterPilot:
                      checkinForm.wouldPayAfterPilot.trim() || undefined,
                    nextStepAgreed: checkinForm.nextStepAgreed.trim() || undefined,
                  });
                  setCheckinOpen(false);
                }}
              >
                <div className="space-y-2">
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Data</Label>
                  <Input
                    type="date"
                    value={checkinForm.date}
                    onChange={(e) => setCheckinForm((s) => ({ ...s, date: e.target.value }))}
                    className="bg-background border-card-border h-11"
                  />
                </div>

                <div className="space-y-2">
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Quem participou</Label>
                  <Input
                    value={checkinForm.participants}
                    onChange={(e) =>
                      setCheckinForm((s) => ({ ...s, participants: e.target.value }))
                    }
                    className="bg-background border-card-border h-11"
                    placeholder="Ex.: Jhown + Gabriel"
                  />
                </div>

                <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                  <Field label="O que ele usou nesta semana" value={checkinForm.usedThisWeek} onChange={(v) => setCheckinForm((s) => ({ ...s, usedThisWeek: v }))} />
                  <Field label="O que funcionou" value={checkinForm.whatWorked} onChange={(v) => setCheckinForm((s) => ({ ...s, whatWorked: v }))} />
                  <Field label="O que travou" value={checkinForm.whatBlocked} onChange={(v) => setCheckinForm((s) => ({ ...s, whatBlocked: v }))} />
                  <Field label="Parte mais útil" value={checkinForm.mostUsefulPart} onChange={(v) => setCheckinForm((s) => ({ ...s, mostUsefulPart: v }))} />
                  <Field label="Fez fora do sistema" value={checkinForm.doneOutsideSystem} onChange={(v) => setCheckinForm((s) => ({ ...s, doneOutsideSystem: v }))} />
                  <Field label="Bugs relatados" value={checkinForm.bugsReported} onChange={(v) => setCheckinForm((s) => ({ ...s, bugsReported: v }))} />
                  <Field label="Pedidos de funcionalidade" value={checkinForm.featureRequests} onChange={(v) => setCheckinForm((s) => ({ ...s, featureRequests: v }))} />
                  <Field label="Percebeu valor financeiro?" value={checkinForm.perceivedFinancialValue} onChange={(v) => setCheckinForm((s) => ({ ...s, perceivedFinancialValue: v }))} />
                  <Field label="Continuaria usando?" value={checkinForm.wouldContinueUsing} onChange={(v) => setCheckinForm((s) => ({ ...s, wouldContinueUsing: v }))} />
                  <Field label="Aceitaria pagar depois?" value={checkinForm.wouldPayAfterPilot} onChange={(v) => setCheckinForm((s) => ({ ...s, wouldPayAfterPilot: v }))} />
                </div>

                <div className="space-y-2">
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Próximo passo acordado</Label>
                  <Textarea
                    value={checkinForm.nextStepAgreed}
                    onChange={(e) =>
                      setCheckinForm((s) => ({ ...s, nextStepAgreed: e.target.value }))
                    }
                    className="bg-background border-card-border"
                  />
                </div>

                <Button type="submit" className="w-full bg-primary hover:brightness-110 text-white font-bold py-6 shadow-lg shadow-primary/20">
                  Salvar check-in
                </Button>
              </form>
            </DialogContent>
          </Dialog>
        </CardContent>
      </Card>

      {ctId && panel === undefined && (
        <div className="flex items-center justify-center h-[240px]">
          <Loader2 className="w-8 h-8 animate-spin text-primary" />
        </div>
      )}

      {ctId && panel && (
        <>
          {(() => {
            const hasP0 = panel.issues.openP0 > 0;
            const hasP1 = panel.issues.openP1 > 0;
            const pixOk = panel.finance.pixRealConfirmed;
            const health = hasP0 ? "vermelho" : hasP1 || !pixOk ? "amarelo" : "verde";
            const label =
              health === "vermelho"
                ? "Vermelho"
                : health === "amarelo"
                  ? "Amarelo"
                  : "Verde";
            const reason =
              health === "vermelho"
                ? "Existe bug P0 aberto."
                : health === "amarelo"
                  ? hasP1
                    ? "Existem bugs P1 abertos ou Pix ainda não confirmado."
                    : "Pix real ainda não confirmado."
                  : "Fluxo financeiro sem P0/P1 abertos.";
            const cls =
              health === "vermelho"
                ? "bg-red-500/5 border-red-500/20"
                : health === "amarelo"
                  ? "bg-yellow-500/5 border-yellow-500/20"
                  : "bg-green-500/5 border-green-500/20";
            return (
              <Card className={`border rounded-2xl shadow-card ${cls}`}>
                <CardContent className="pt-6 flex items-start gap-3">
                  <AlertTriangle className="w-5 h-5 text-primary mt-0.5" />
                  <div className="space-y-1">
                    <div className="text-white font-bold">Saúde do Piloto: {label}</div>
                    <div className="text-sm text-[#B8BDC7]">{reason}</div>
                  </div>
                </CardContent>
              </Card>
            );
          })()}

          <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
            <Card className="bg-card border-card-border rounded-2xl shadow-card">
              <CardHeader className="pb-2">
                <CardTitle className="text-white text-sm">Informações do CT</CardTitle>
              </CardHeader>
              <CardContent className="space-y-2 text-sm text-[#B8BDC7]">
                <div className="flex justify-between gap-4">
                  <span>Nome</span>
                  <span className="text-white font-semibold">{panel.ct.name}</span>
                </div>
                <div className="flex justify-between gap-4">
                  <span>Piloto habilitado</span>
                  <Badge variant="outline" className="border-card-border">
                    {panel.ct.pilotEnabled ? "Sim" : "Não"}
                  </Badge>
                </div>
                <div className="flex justify-between gap-4">
                  <span>QR/link público</span>
                  <Badge variant="outline" className="border-card-border">
                    {publicUrl ? "Configurado" : "Não configurado"}
                  </Badge>
                </div>
              </CardContent>
            </Card>

            <Card className="bg-card border-card-border rounded-2xl shadow-card">
              <CardHeader className="pb-2">
                <CardTitle className="text-white text-sm">Clientes</CardTitle>
              </CardHeader>
              <CardContent className="space-y-2 text-sm text-[#B8BDC7]">
                <div className="flex justify-between gap-4">
                  <span>Clientes cadastrados</span>
                  <span className="text-white font-semibold">{panel.clients.total}</span>
                </div>
                <div className="flex justify-between gap-4">
                  <span>Pix gerados</span>
                  <span className="text-white font-semibold">
                    {panel.usage.counts.pix_created ?? "Não medido ainda"}
                  </span>
                </div>
                <div className="flex justify-between gap-4">
                  <span>Pix pagos</span>
                  <span className="text-white font-semibold">
                    {panel.usage.counts.pix_paid ?? "Não medido ainda"}
                  </span>
                </div>
              </CardContent>
            </Card>

            <Card className="bg-card border-card-border rounded-2xl shadow-card">
              <CardHeader className="pb-2">
                <CardTitle className="text-white text-sm">Financeiro do piloto</CardTitle>
              </CardHeader>
              <CardContent className="space-y-2 text-sm text-[#B8BDC7]">
                <div className="flex justify-between gap-4">
                  <span>Paid</span>
                  <span className="text-white font-semibold">{panel.finance.paymentsPaid}</span>
                </div>
                <div className="flex justify-between gap-4">
                  <span>Pending</span>
                  <span className="text-white font-semibold">{panel.finance.paymentsPending}</span>
                </div>
                <div className="flex justify-between gap-4">
                  <span>Late</span>
                  <span className="text-white font-semibold">{panel.finance.paymentsLate}</span>
                </div>
                <div className="flex justify-between gap-4">
                  <span>Recebido (Pix)</span>
                  <span className="text-white font-semibold">{formatCurrency(panel.finance.received)}</span>
                </div>
                <div className="flex justify-between gap-4">
                  <span>Pix real confirmado</span>
                  <Badge variant="outline" className="border-card-border">
                    {panel.finance.pixRealConfirmed ? "Sim" : "Não"}
                  </Badge>
                </div>
              </CardContent>
            </Card>
          </div>

          {(panel.issues.openP0 > 0 || panel.issues.openP1 > 0) && (
            <Card className="bg-red-500/5 border border-red-500/20 rounded-2xl shadow-card">
              <CardContent className="pt-6 flex items-start gap-3">
                <AlertTriangle className="w-5 h-5 text-red-400 mt-0.5" />
                <div className="space-y-1">
                  <div className="text-white font-bold">
                    Bugs críticos abertos (P0/P1)
                  </div>
                  <div className="text-sm text-[#B8BDC7]">
                    P0: {panel.issues.openP0} · P1: {panel.issues.openP1}. Priorize estabilidade antes de novas funcionalidades.
                  </div>
                  <Button
                    className="mt-2 bg-primary hover:brightness-110 text-white"
                    onClick={() => setLocation(adminPath("/validacao/bugs"))}
                  >
                    Ver bugs <Bug className="w-4 h-4 ml-2" />
                  </Button>
                </div>
              </CardContent>
            </Card>
          )}
        </>
      )}
    </div>
  );
}

function Field({
  label,
  value,
  onChange,
}: {
  label: string;
  value: string;
  onChange: (value: string) => void;
}) {
  return (
    <div className="space-y-2">
      <Label className="text-xs font-bold uppercase text-[#6A7180]">{label}</Label>
      <Textarea
        value={value}
        onChange={(e) => onChange(e.target.value)}
        className="bg-background border-card-border"
      />
    </div>
  );
}

