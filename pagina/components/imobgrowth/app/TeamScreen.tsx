"use client";

import { useState } from "react";
import { toast } from "sonner";
import { Switch } from "@/components/ui/switch";
import { useAction, useTeam, useTenant } from "@/lib/imob-app/queries";
import { Btn, Card, Empty, Field, Modal, Page, Pill, QueryState, Select, copy, inputClass } from "./ui";

type Access = { email: string; tempPassword: string };

export default function TeamScreen() {
  const manager = !!useTenant().data?.isManager;
  const team = useTeam(manager);
  const { busy, save } = useAction();
  const [adding, setAdding] = useState(false);
  const [access, setAccess] = useState<Access | null>(null);
  const [f, setF] = useState({ name: "", email: "" });
  if (!manager) return <Page title="Equipe"><Empty>Só o gestor da imobiliária vê a equipe.</Empty></Page>;
  const t = team.data;

  return (
    <Page title="Equipe" subtitle={t?.maxUsers ? `Seu plano permite ${t.maxUsers} usuário(s)` : undefined} actions={<Btn onClick={() => setAdding(true)}>Novo corretor</Btn>}>
      <QueryState q={team} />
      {t && (
        <>
          <Card className="flex items-center justify-between gap-3">
            <div>
              <p className="text-sm font-semibold">Distribuir leads automaticamente</p>
              <p className="text-xs text-muted-foreground">Cada lead do site ou dos portais vai para quem está há mais tempo sem receber.</p>
            </div>
            <Switch checked={t.rotation} disabled={busy} onCheckedChange={(enabled) => void save("setRotation", { enabled })} />
          </Card>
          {t.rotation && (
            <Card className="flex flex-wrap items-center justify-between gap-3">
              <div>
                <p className="text-sm font-semibold">Repassar lead sem resposta</p>
                <p className="max-w-xl text-xs text-muted-foreground">
                  Vai para o próximo corretor, das 8h às 20h, no máximo 2 vezes. Conta só o que é feito no app ou no painel:
                  resposta mandada direto do celular não é vista.
                </p>
              </div>
              <Select className="max-w-44" disabled={busy} value={String(t.slaMinutes ?? "")} placeholder="Desligado"
                options={{ ...(t.slaMinutes ? { [t.slaMinutes]: `${t.slaMinutes} minutos` } : {}), "15": "15 minutos", "30": "30 minutos", "60": "1 hora", "120": "2 horas", "240": "4 horas" }}
                onChange={(e) => void save("setRotationSla", { minutes: Number(e.target.value) }, "Prazo salvo")} />
            </Card>
          )}
          <div className="grid gap-3 lg:grid-cols-2">
            {t.members.map((m) => (
              <Card key={m.userId} className="space-y-2">
                <div className="flex items-center justify-between gap-2">
                  <div className="min-w-0">
                    <p className="truncate font-semibold">{m.name}</p>
                    <p className="truncate text-xs text-muted-foreground">{m.email}</p>
                  </div>
                  <Pill color={m.active ? "#34D399" : "#94A3B8"}>{m.role === "imobgrowth_admin" ? "Gestor" : m.active ? "Corretor" : "Sem acesso"}</Pill>
                </div>
                <p className="text-sm text-muted-foreground">
                  No mês: {m.leadsMonth} leads · {m.wonMonth} fechados · {m.waiting} aguardando · {m.lateTasks} atrasadas
                </p>
                <div className="flex flex-wrap items-center gap-3">
                  <label className="flex items-center gap-2 text-sm">
                    <Switch checked={m.inRotation} disabled={busy} onCheckedChange={(inRotation) => void save("updateMember", { userId: m.userId, inRotation })} /> Na distribuição
                  </label>
                  {m.role === "imobgrowth_corretor" && (
                    <>
                      <Btn variant="ghost" onClick={async () => { const out = await save<Access>("resetMemberPassword", { userId: m.userId }); if (out) setAccess(out); }}>Nova senha</Btn>
                      <Btn variant={m.active ? "danger" : "ghost"} onClick={() => confirm(m.active ? `Desativar o acesso de ${m.name}? Os atendimentos abertos voltam para o gestor.` : `Reativar ${m.name}?`) && void save("updateMember", { userId: m.userId, active: !m.active })}>
                        {m.active ? "Desativar" : "Reativar"}
                      </Btn>
                    </>
                  )}
                </div>
              </Card>
            ))}
          </div>
        </>
      )}
      <Modal open={adding} onClose={() => setAdding(false)} title="Novo corretor">
        <form className="space-y-3" onSubmit={async (e) => {
          e.preventDefault();
          const out = await save<Access>("addMember", f);
          if (out) { setAccess(out); setAdding(false); setF({ name: "", email: "" }); }
        }}>
          <Field label="Nome"><input className={inputClass} value={f.name} onChange={(e) => setF({ ...f, name: e.target.value })} required /></Field>
          <Field label="E-mail"><input className={inputClass} type="email" value={f.email} onChange={(e) => setF({ ...f, email: e.target.value })} required /></Field>
          <Btn type="submit" loading={busy} className="w-full">Criar acesso</Btn>
        </form>
      </Modal>
      {access && (
        <Modal open onClose={() => setAccess(null)} title="Acesso criado">
          <p className="text-sm">A senha temporária aparece só agora.</p>
          <p className="rounded-lg bg-muted p-3 font-mono text-sm">{access.email}<br />{access.tempPassword}</p>
          <Btn onClick={() => void copy(`${access.email}\n${access.tempPassword}`, toast.success)}>Copiar</Btn>
        </Modal>
      )}
    </Page>
  );
}
