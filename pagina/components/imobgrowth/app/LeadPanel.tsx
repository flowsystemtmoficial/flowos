"use client";

import { Check, Trash2 } from "lucide-react";
import { useState } from "react";
import { Sheet, SheetContent, SheetHeader, SheetTitle } from "@/components/ui/sheet";
import { registerContact } from "@/lib/imob-app/api";
import { useAction, useImob, useProperties, useStages, useTeam, useTenant } from "@/lib/imob-app/queries";
import {
  LOST_REASONS, SOURCES, brl, dateOnly, dateTime, leadLabel, whatsappUrl,
  type Lead, type LeadDetail, type LeadEvent, type Proposal, type Task, type Tenant, type WaThread,
} from "@/lib/imob-app/types";
import { cn } from "@/lib/utils";
import { CopilotLead } from "./Copilot";
import { TaskForm } from "./TaskForm";
import { Btn, Card, Field, Pill, QueryState, Select, inputClass } from "./ui";

const TABS = { resumo: "Resumo", conversa: "Conversa", propostas: "Propostas", copiloto: "Copiloto" } as const;
type Tab = keyof typeof TABS;

const eventText = (e: LeadEvent, stageName: (key: string) => string) =>
  e.kind === "created" ? "Atendimento criado"
    : e.kind === "status" ? `Movido para ${stageName(e.detail ?? "")}`
    : e.kind === "task_created" ? `Agendado: ${e.detail ?? ""}`
    : e.kind === "task_done" ? `Concluído: ${e.detail ?? ""}`
    : e.detail ?? "";

export function LeadPanel({ leadId, onClose }: { leadId: string | null; onClose: () => void }) {
  return (
    <Sheet open={!!leadId} onOpenChange={(v) => !v && onClose()}>
      <SheetContent className="w-full overflow-y-auto sm:max-w-xl" aria-describedby={undefined}>
        {leadId && <Body key={leadId} leadId={leadId} />}
      </SheetContent>
    </Sheet>
  );
}

function Body({ leadId }: { leadId: string }) {
  const detail = useImob<LeadDetail>("getLead", { id: leadId });
  const tenant = useTenant().data;
  const [tab, setTab] = useState<Tab>("resumo");
  const [draft, setDraft] = useState("");
  const lead = detail.data?.lead;
  return (
    <div className="space-y-4">
      <SheetHeader><SheetTitle>{lead ? leadLabel(lead) : "Atendimento"}</SheetTitle></SheetHeader>
      <QueryState q={detail} />
      {lead && tenant && detail.data && (
        <>
          <div className="flex gap-1 border-b border-border">
            {(Object.keys(TABS) as Tab[]).map((t) => (
              <button key={t} type="button" onClick={() => setTab(t)}
                className={cn("cursor-pointer border-b-2 border-transparent px-3 py-2 text-sm", tab === t && "border-primary font-semibold")}>
                {TABS[t]}
              </button>
            ))}
          </div>
          {tab === "resumo" && <Summary lead={lead} tenant={tenant} events={detail.data.events} tasks={detail.data.tasks} />}
          {tab === "conversa" && <Conversation lead={lead} text={draft} setText={setDraft} />}
          {tab === "propostas" && <Proposals lead={lead} manager={tenant.isManager} />}
          {tab === "copiloto" && <CopilotLead lead={lead} tenant={tenant} onUse={(t) => { setDraft(t); setTab("conversa"); }} />}
        </>
      )}
    </div>
  );
}

function Summary({ lead, tenant, events, tasks }: { lead: Lead; tenant: Tenant; events: LeadEvent[]; tasks: Task[] }) {
  const team = useTeam(tenant.isManager);
  const stages = useStages();
  const { busy, save } = useAction();
  const [contact, setContact] = useState({ name: lead.name ?? "", phone: lead.phone ?? "", email: lead.email ?? "" });
  const [notes, setNotes] = useState(lead.notes ?? "");
  const [note, setNote] = useState("");
  const [scheduling, setScheduling] = useState(false);
  const set = (k: keyof typeof contact) => (e: { target: { value: string } }) => setContact({ ...contact, [k]: e.target.value });

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center gap-2">
        <Select className="max-w-44" options={stages.names} value={lead.status} onChange={(e) => void save("updateLead", { id: lead._id, status: e.target.value })} />
        <Pill>{SOURCES[lead.source] ?? lead.source}</Pill>
        {lead.phone && <a href={whatsappUrl(lead.phone)} onClick={() => registerContact(lead._id)} target="_blank" rel="noreferrer" className="text-sm font-semibold text-primary">Abrir no WhatsApp</a>}
      </div>
      {stages.active.some((s) => s.key === lead.status && s.kind === "lost") && (
        <Field label="Motivo da perda">
          <Select placeholder="Não informado" value={lead.lostReason ?? ""} options={LOST_REASONS}
            onChange={(e) => e.target.value && void save("updateLead", { id: lead._id, lostReason: e.target.value }, "Motivo salvo")} />
        </Field>
      )}
      {lead.propertyTitle && <p className="text-sm">Interesse: <strong>{lead.propertyTitle}</strong></p>}
      {lead.message && <p className="rounded-lg bg-muted p-3 text-sm">“{lead.message}”</p>}
      {team.data && (
        <Field label="Quem atende">
          <Select placeholder="Sem responsável" value={lead.assignedTo ?? ""} options={Object.fromEntries(team.data.members.filter((m) => m.active || m.userId === lead.assignedTo).map((m) => [m.userId, m.name]))}
            onChange={(e) => void save("assignLead", { id: lead._id, userId: e.target.value || null }, "Responsável atualizado")} />
        </Field>
      )}

      <Card className="space-y-2">
        <p className="text-sm font-semibold">Contato</p>
        <input className={inputClass} placeholder="Nome" value={contact.name} onChange={set("name")} />
        <div className="grid grid-cols-2 gap-2">
          <input className={inputClass} placeholder="Telefone" value={contact.phone} onChange={set("phone")} />
          <input className={inputClass} placeholder="E-mail" value={contact.email} onChange={set("email")} />
        </div>
        <Btn variant="ghost" loading={busy} onClick={() => void save("updateLeadContact", { id: lead._id, ...contact }, "Contato salvo")}>Salvar contato</Btn>
      </Card>

      <Card className="space-y-2">
        <div className="flex items-center justify-between">
          <p className="text-sm font-semibold">Agenda</p>
          <Btn variant="ghost" onClick={() => setScheduling(true)}>Agendar</Btn>
        </div>
        {tasks.length === 0 && <p className="text-sm text-muted-foreground">Nada agendado.</p>}
        {tasks.map((t) => (
          <div key={t._id} className="flex items-center gap-2 text-sm">
            <Btn variant="ghost" className="p-1.5" aria-label={t.doneAt ? "Reabrir" : "Concluir"} onClick={() => void save("setTaskDone", { id: t._id, done: !t.doneAt })}>
              <Check className={cn("size-3.5", !t.doneAt && "opacity-20")} />
            </Btn>
            <span className={cn("flex-1", t.doneAt && "text-muted-foreground line-through")}>{t.title} · {dateTime(t.dueAt)}</span>
            <Btn variant="ghost" className="p-1.5" aria-label="Excluir" onClick={() => void save("deleteTask", { id: t._id })}><Trash2 className="size-3.5" /></Btn>
          </div>
        ))}
      </Card>

      <Card className="space-y-2">
        <Field label="Perfil, orçamento, preferências"><textarea className={inputClass} rows={3} value={notes} onChange={(e) => setNotes(e.target.value)} /></Field>
        <Btn variant="ghost" loading={busy} onClick={() => void save("updateLead", { id: lead._id, notes }, "Observações salvas")}>Salvar observações</Btn>
      </Card>

      <div className="space-y-2">
        <div className="flex gap-2">
          <input className={inputClass} placeholder="Registrar um contato ou anotação" value={note} onChange={(e) => setNote(e.target.value)} />
          <Btn disabled={!note.trim()} loading={busy} onClick={async () => { if (await save("addLeadNote", { id: lead._id, text: note })) setNote(""); }}>Registrar</Btn>
        </div>
        {events.map((e) => (
          <div key={e._id} className="border-l-2 border-border pl-3 text-sm">
            <p>{eventText(e, stages.label)}</p>
            <p className="text-xs text-muted-foreground">{dateTime(e.createdAt)}</p>
          </div>
        ))}
      </div>
      {scheduling && <TaskForm leadId={lead._id} onClose={() => setScheduling(false)} />}
    </div>
  );
}

function Conversation({ lead, text, setText }: { lead: Lead; text: string; setText: (v: string) => void }) {
  const thread = useImob<WaThread>("listLeadMessages", { leadId: lead._id }, { refetchInterval: 10_000 });
  const { busy, save } = useAction();
  const t = thread.data;
  if (!t) return <QueryState q={thread} />;
  return (
    <div className="space-y-3">
      {!t.connected && <p className="text-sm text-muted-foreground">Conecte o WhatsApp da imobiliária na tela WhatsApp para conversar por aqui.</p>}
      <div className="flex max-h-[50vh] flex-col-reverse overflow-y-auto">
        <div className="space-y-2">
          {t.messages.map((m) => (
            <div key={m._id} className={cn("max-w-[80%] rounded-2xl px-3 py-2 text-sm", m.direction === "out" ? "ml-auto bg-primary text-primary-foreground" : "bg-muted")}>
              <p className="whitespace-pre-wrap break-words">{m.kind === "audio" ? "🎤 Áudio (ouça no celular)" : m.body || "Anexo (veja no celular)"}</p>
              <p className="text-[10px] opacity-70">{dateTime(m.at)}</p>
            </div>
          ))}
        </div>
      </div>
      {t.blocked && <p className="text-sm text-amber-500">{t.blocked}</p>}
      <textarea className={inputClass} rows={3} placeholder="Escreva a mensagem" value={text} onChange={(e) => setText(e.target.value)} />
      <div className="flex gap-2">
        {t.connected && !t.blocked && (
          <Btn loading={busy} disabled={!text.trim()} onClick={async () => { if (await save("sendLeadMessage", { leadId: lead._id, text })) setText(""); }}>Enviar</Btn>
        )}
        {lead.phone && <a href={whatsappUrl(lead.phone, text)} onClick={() => registerContact(lead._id)} target="_blank" rel="noreferrer" className="self-center text-sm font-semibold text-primary">Enviar pelo meu WhatsApp</a>}
      </div>
    </div>
  );
}

function Proposals({ lead, manager }: { lead: Lead; manager: boolean }) {
  const list = useImob<Proposal[]>("listProposals", { leadId: lead._id });
  const properties = useProperties();
  const { busy, save } = useAction();
  const [f, setF] = useState({ kind: "offer", amount: "", propertyId: lead.propertyId ?? "", conditions: "", commissionPercent: "", brokerPercent: "", validUntil: "" });
  const set = (k: keyof typeof f) => (e: { target: { value: string } }) => setF({ ...f, [k]: e.target.value });

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    const out = await save("createProposal", { ...f, leadId: lead._id, amount: Number(f.amount) }, "Proposta registrada");
    if (out) setF({ ...f, amount: "", conditions: "", validUntil: "" });
  }

  return (
    <div className="space-y-3">
      <QueryState q={list} />
      {list.data?.map((p) => (
        <Card key={p._id} className="space-y-1 p-3">
          <div className="flex items-center justify-between">
            <strong>{brl(p.amount)}</strong>
            <Pill color={p.status === "accepted" ? "#34D399" : p.status === "rejected" ? "#F87171" : "#F59E0B"}>
              {p.status === "accepted" ? "Aceita" : p.status === "rejected" ? "Recusada" : "Aguardando"}
            </Pill>
          </div>
          <p className="text-xs text-muted-foreground">{p.kind === "counter" ? "Contraproposta" : "Proposta"} · {p.propertyTitle} · {dateTime(p.createdAt)}{p.validUntil ? ` · válida até ${dateOnly(p.validUntil)}` : ""}</p>
          {p.conditions && <p className="text-sm">{p.conditions}</p>}
          {manager && p.status === "pending" && (
            <div className="flex gap-2 pt-1">
              <Btn loading={busy} onClick={() => confirm("Aceitar fecha o atendimento e reserva o imóvel. Continuar?") && void save("decideProposal", { id: p._id, status: "accepted" }, "Proposta aceita")}>Aceitar</Btn>
              <Btn variant="danger" onClick={() => void save("decideProposal", { id: p._id, status: "rejected" }, "Proposta recusada")}>Recusar</Btn>
            </div>
          )}
        </Card>
      ))}
      <Card>
        <form onSubmit={submit} className="space-y-2">
          <p className="text-sm font-semibold">Nova proposta</p>
          <div className="grid grid-cols-2 gap-2">
            <Select options={{ offer: "Proposta", counter: "Contraproposta" }} value={f.kind} onChange={set("kind")} />
            <input className={inputClass} type="number" min="1" step="any" placeholder="Valor (R$)" value={f.amount} onChange={set("amount")} required />
          </div>
          <Select placeholder="Escolha o imóvel" value={f.propertyId} onChange={set("propertyId")} required options={Object.fromEntries((properties.data ?? []).map((p) => [p._id, p.title]))} />
          <Field label="Válida até (opcional)"><input className={inputClass} type="date" value={f.validUntil} onChange={set("validUntil")} /></Field>
          <textarea className={inputClass} rows={2} placeholder="Condições" value={f.conditions} onChange={set("conditions")} />
          {manager && (
            <div className="grid grid-cols-2 gap-2">
              <input className={inputClass} placeholder="Comissão %" value={f.commissionPercent} onChange={set("commissionPercent")} />
              <input className={inputClass} placeholder="Parte do corretor %" value={f.brokerPercent} onChange={set("brokerPercent")} />
            </div>
          )}
          <Btn type="submit" loading={busy}>Registrar proposta</Btn>
        </form>
      </Card>
    </div>
  );
}
