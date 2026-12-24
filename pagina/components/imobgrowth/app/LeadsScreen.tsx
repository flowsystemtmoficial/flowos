"use client";

import { usePathname, useRouter, useSearchParams } from "next/navigation";
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction, useLeads, useProperties, useStages, useTeam, useTenant } from "@/lib/imob-app/queries";
import {
  CHANNELS, PURPOSES, SOURCES, dateTime, isClick, leadLabel, type Lead,
} from "@/lib/imob-app/types";
import { cn } from "@/lib/utils";
import { FunnelBoard } from "./FunnelBoard";
import { LeadPanel } from "./LeadPanel";
import { Btn, Empty, Field, Modal, Page, Pill, QueryState, Select, inputClass } from "./ui";

export default function LeadsScreen() {
  const leads = useLeads();
  const tenant = useTenant().data;
  const team = useTeam(!!tenant?.isManager);
  const stages = useStages();
  const router = useRouter();
  const pathname = usePathname();
  const params = useSearchParams();
  const [view, setView] = useState<"board" | "list">("board");
  const [search, setSearch] = useState("");
  const [broker, setBroker] = useState("");
  const [showClicks, setShowClicks] = useState(false);

  const open = (id: string) => router.replace(`${pathname}?lead=${id}`, { scroll: false });
  const close = () => router.replace(pathname, { scroll: false });

  const term = search.trim().toLowerCase();
  const list = (leads.data ?? []).filter(
    (l) =>
      (showClicks || !isClick(l)) &&
      (!broker || l.assignedTo === broker) &&
      (!term || `${l.name} ${l.phone} ${l.email} ${l.propertyTitle}`.toLowerCase().includes(term)),
  );

  return (
    <Page
      title="Atendimentos"
      subtitle={`${list.filter(stages.isOpen).length} em aberto`}
      actions={<>
        <Btn variant="ghost" onClick={() => setView(view === "board" ? "list" : "board")}>{view === "board" ? "Ver em lista" : "Ver em funil"}</Btn>
        <Btn onClick={() => router.replace(`${pathname}?novo=1`, { scroll: false })}>Novo atendimento</Btn>
      </>}
    >
      <div className="flex flex-wrap items-center gap-2">
        <input className={cn(inputClass, "max-w-xs")} placeholder="Nome, telefone, e-mail ou imóvel" value={search} onChange={(e) => setSearch(e.target.value)} />
        {team.data && (
          <Select className="max-w-52" placeholder="Todos os corretores" value={broker} onChange={(e) => setBroker(e.target.value)}
            options={Object.fromEntries(team.data.members.map((m) => [m.userId, m.name]))} />
        )}
        <label className="flex items-center gap-2 text-sm text-muted-foreground">
          <input type="checkbox" checked={showClicks} onChange={(e) => setShowClicks(e.target.checked)} /> Mostrar cliques no WhatsApp
        </label>
      </div>
      <QueryState q={leads} />
      {leads.data && view === "board" && (
        <FunnelBoard leads={list} manager={!!tenant?.isManager} onOpen={open} />
      )}
      {leads.data && view === "list" && (
        list.length === 0 ? <Empty>Nenhum atendimento com esses filtros.</Empty> : (
          <div className="overflow-x-auto rounded-2xl border border-border bg-card">
            <table className="w-full text-left text-sm">
              <thead className="text-xs text-muted-foreground">
                <tr>{["Cliente", "Interesse", "Etapa", "Origem", "Responsável", "Chegou"].map((h) => <th key={h} className="p-3">{h}</th>)}</tr>
              </thead>
              <tbody>
                {list.map((l) => (
                  <tr key={l._id} onClick={() => open(l._id)} className="cursor-pointer border-t border-border hover:bg-muted">
                    <td className="p-3 font-semibold">{leadLabel(l)}</td>
                    <td className="p-3">{l.propertyTitle}</td>
                    <td className="p-3"><Pill color={stages.color(l.status)}>{stages.label(l.status)}</Pill></td>
                    <td className="p-3">{SOURCES[l.source]}</td>
                    <td className="p-3">{l.assignedName}</td>
                    <td className="p-3 text-muted-foreground">{dateTime(l.createdAt)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )
      )}
      <LeadPanel leadId={params.get("lead")} onClose={close} />
      {params.get("novo") && <NewLead onClose={close} onCreated={open} />}
    </Page>
  );
}

function NewLead({ onClose, onCreated }: { onClose: () => void; onCreated: (id: string) => void }) {
  const properties = useProperties();
  const tenant = useTenant().data;
  const team = useTeam(!!tenant?.isManager);
  const leads = useLeads();
  const { busy, run } = useAction();
  const [f, setF] = useState({ name: "", phone: "", email: "", channel: "ligacao", purpose: "sale", propertyId: "", message: "", assignee: "" });
  const set = (k: keyof typeof f) => (e: { target: { value: string } }) => setF({ ...f, [k]: e.target.value });
  const digits = f.phone.replace(/\D/g, "");
  const same = digits.length >= 8 ? leads.data?.find((l) => l.phone?.replace(/\D/g, "").endsWith(digits.slice(-8))) : undefined;

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    const { assignee, ...data } = f;
    const lead = await run(async () => {
      const created = await mutate<{ _id: string }>("imob:createLead", data);
      if (assignee) await mutate("imob:assignLead", { id: created._id, userId: assignee });
      return created;
    }, "Atendimento criado");
    if (lead) onCreated(lead._id);
  }

  return (
    <Modal open onClose={onClose} title="Novo atendimento" wide>
      <form onSubmit={submit} className="grid gap-3 sm:grid-cols-2">
        <Field label="Nome"><input className={inputClass} value={f.name} onChange={set("name")} required autoFocus /></Field>
        <Field label="Telefone / WhatsApp"><input className={inputClass} value={f.phone} onChange={set("phone")} /></Field>
        {same && (
          <button type="button" onClick={() => onCreated(same._id)} className="cursor-pointer text-left text-sm text-primary sm:col-span-2">
            {leadLabel(same)} já é cliente desde {dateTime(same.createdAt)}. Abrir a ficha.
          </button>
        )}
        <Field label="E-mail"><input className={inputClass} type="email" value={f.email} onChange={set("email")} /></Field>
        <Field label="Origem do atendimento"><Select options={CHANNELS} value={f.channel} onChange={set("channel")} /></Field>
        <Field label="Procura"><Select options={PURPOSES} value={f.purpose} onChange={set("purpose")} /></Field>
        <Field label="Imóvel de interesse (opcional)">
          <Select placeholder="Nenhum" value={f.propertyId} onChange={set("propertyId")} options={Object.fromEntries((properties.data ?? []).map((p) => [p._id, p.title]))} />
        </Field>
        <Field label="O que procura" className="sm:col-span-2"><textarea className={inputClass} rows={3} value={f.message} onChange={set("message")} /></Field>
        {team.data && (
          <Field label="Responsável" className="sm:col-span-2">
            <Select placeholder="Eu mesmo" value={f.assignee} onChange={set("assignee")} options={Object.fromEntries(team.data.members.filter((m) => m.active).map((m) => [m.userId, m.name]))} />
          </Field>
        )}
        <Btn type="submit" loading={busy} className="sm:col-span-2">Criar atendimento</Btn>
      </form>
    </Modal>
  );
}
