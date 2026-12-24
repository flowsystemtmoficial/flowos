"use client";

import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction, useLeads, useStages, useTeam, useTenant } from "@/lib/imob-app/queries";
import { isClick, leadLabel } from "@/lib/imob-app/types";
import { Btn, Card, Empty, Page, QueryState, Select } from "./ui";

export default function TransferScreen() {
  const manager = !!useTenant().data?.isManager;
  const leads = useLeads();
  const team = useTeam(manager);
  const stages = useStages();
  const { busy, run } = useAction();
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
  const [picked, setPicked] = useState<Set<string>>(new Set());
  if (!manager) return <Page title="Transferir leads"><Empty>Só o gestor da imobiliária transfere leads.</Empty></Page>;

  const list = (leads.data ?? []).filter((l) => stages.isOpen(l) && !isClick(l) && (!from || (from === "none" ? !l.assignedTo : l.assignedTo === from)));
  const selected = list.filter((l) => picked.has(l._id));
  const members = team.data?.members ?? [];
  const toggle = (id: string) => {
    const next = new Set(picked);
    if (!next.delete(id)) next.add(id);
    setPicked(next);
  };

  async function transfer() {
    await run(async () => {
      for (const l of selected) await mutate("imob:assignLead", { id: l._id, userId: to });
    }, `${selected.length} transferido(s)`);
    setPicked(new Set());
  }

  return (
    <Page title="Transferir leads" subtitle="Passe atendimentos em aberto de um corretor para outro">
      <Card className="flex flex-wrap items-center gap-2">
        <Select className="max-w-56" placeholder="De: todos" value={from} onChange={(e) => { setFrom(e.target.value); setPicked(new Set()); }}
          options={{ none: "Sem responsável", ...Object.fromEntries(members.map((m) => [m.userId, m.name])) }} />
        <Select className="max-w-56" placeholder="Para quem?" value={to} onChange={(e) => setTo(e.target.value)}
          options={Object.fromEntries(members.filter((m) => m.active).map((m) => [m.userId, m.name]))} />
        <Btn variant="ghost" onClick={() => setPicked(new Set(selected.length === list.length ? [] : list.map((l) => l._id)))}>Selecionar todos</Btn>
        <Btn className="ml-auto" loading={busy} disabled={!to || !selected.length} onClick={transfer}>Transferir {selected.length || ""}</Btn>
      </Card>
      <QueryState q={leads} />
      {leads.data && list.length === 0 && <Empty>Nada para transferir.</Empty>}
      <div className="space-y-2">
        {list.map((l) => (
          <label key={l._id} className="flex cursor-pointer items-center gap-3 rounded-xl border border-border bg-card p-3 text-sm">
            <input type="checkbox" checked={picked.has(l._id)} onChange={() => toggle(l._id)} />
            <span className="flex-1 font-semibold">{leadLabel(l)}</span>
            <span className="text-muted-foreground">{stages.label(l.status)} · {l.assignedName ?? "Sem responsável"}</span>
          </label>
        ))}
      </div>
    </Page>
  );
}
