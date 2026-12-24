"use client";

import { DndContext, DragOverlay, PointerSensor, useDraggable, useDroppable, useSensor, useSensors, type DragEndEvent } from "@dnd-kit/core";
import { useQueryClient } from "@tanstack/react-query";
import { Check, Plus, Settings2 } from "lucide-react";
import { useState } from "react";
import { toast } from "sonner";
import { mutate } from "@/lib/imob-app/api";
import { useStages } from "@/lib/imob-app/queries";
import { LOST_REASONS, SOURCES, STAGE_COLORS, STAGE_KINDS, dateTime, leadLabel, type Lead, type Stage } from "@/lib/imob-app/types";
import { cn } from "@/lib/utils";
import { Btn, Field, Modal, Pill, Select, inputClass } from "./ui";

/** Etapa nova vai sem `key`: o servidor cria. */
type Draft = Omit<Stage, "key"> & { key?: string };

function LeadCard({ lead, dragging, onOpen }: { lead: Lead; dragging?: boolean; onOpen?: () => void }) {
  return (
    <button type="button" onClick={onOpen} className={cn("w-full cursor-pointer rounded-xl border border-border bg-card p-3 text-left hover:border-primary", dragging && "shadow-2xl")}>
      <p className="truncate text-sm font-semibold">{leadLabel(lead)}</p>
      {lead.propertyTitle && <p className="truncate text-xs text-muted-foreground">{lead.propertyTitle}</p>}
      <div className="mt-2 flex items-center justify-between gap-2">
        <Pill>{SOURCES[lead.source] ?? lead.source}</Pill>
        <span className="text-[11px] text-muted-foreground">{dateTime(lead.createdAt)}</span>
      </div>
      {lead.assignedName && <p className="mt-1 text-[11px] text-muted-foreground">{lead.assignedName}</p>}
    </button>
  );
}

function DraggableLead({ lead, onOpen }: { lead: Lead; onOpen: () => void }) {
  const { setNodeRef, listeners, attributes, isDragging } = useDraggable({ id: lead._id });
  return (
    <div ref={setNodeRef} {...listeners} {...attributes} className={cn(isDragging && "opacity-30")}>
      <LeadCard lead={lead} onOpen={onOpen} />
    </div>
  );
}

/** Renomear e escolher a cor ali mesmo, no topo da coluna. */
function QuickEdit({ stage, onSave, onMore, onClose }: { stage: Stage; onSave: (s: Stage) => void; onMore: () => void; onClose: () => void }) {
  const [name, setName] = useState(stage.name);
  const [color, setColor] = useState(stage.color);
  return (
    <form
      className="mb-2 space-y-2 rounded-xl border border-border bg-card p-2"
      onSubmit={(e) => { e.preventDefault(); if (name.trim()) onSave({ ...stage, name: name.trim(), color }); }}
      onKeyDown={(e) => e.key === "Escape" && onClose()}
    >
      <input className={inputClass} value={name} onChange={(e) => setName(e.target.value)} maxLength={40} autoFocus onFocus={(e) => e.target.select()} aria-label="Nome da etapa" />
      <div className="grid grid-cols-5 gap-1.5">
        {STAGE_COLORS.map((c) => (
          <button key={c} type="button" onClick={() => setColor(c)} aria-label={`Cor ${c}`} className="flex aspect-square cursor-pointer items-center justify-center rounded" style={{ background: c }}>
            {c.toLowerCase() === color.toLowerCase() && <Check className="size-4 text-white" />}
          </button>
        ))}
      </div>
      <button type="button" onClick={onMore} className="flex cursor-pointer items-center gap-1 text-xs text-muted-foreground hover:text-foreground">
        <Settings2 className="size-3" /> Editar etapa
      </button>
      <div className="flex gap-2">
        <Btn type="submit" className="flex-1 py-1.5">Salvar</Btn>
        <Btn variant="ghost" className="py-1.5" onClick={onClose}>Cancelar</Btn>
      </div>
    </form>
  );
}

function Column({ stage, leads, manager, onOpen, onEdit, editor }: {
  stage: Stage; leads: Lead[]; manager: boolean; onOpen: (id: string) => void; onEdit: () => void; editor: React.ReactNode;
}) {
  const drop = useDroppable({ id: stage.key });
  const drag = useDraggable({ id: `col:${stage.key}`, disabled: !manager || !!editor });
  return (
    <div ref={drop.setNodeRef} className={cn("flex w-64 shrink-0 flex-col rounded-2xl border border-transparent border-t-4 bg-muted/50 p-2", drop.isOver && "border-primary", drag.isDragging && "opacity-40")}
      style={{ borderTopColor: stage.color }}>
      <div ref={drag.setNodeRef} {...drag.listeners} {...drag.attributes} className={cn("flex items-center gap-2 px-1 pb-2 text-sm font-semibold", manager && "cursor-grab")}>
        {manager ? (
          <button type="button" onClick={onEdit} title="Renomear ou mudar a cor" className="truncate cursor-text rounded px-1 text-left hover:bg-muted">{stage.name}</button>
        ) : (
          <span className="truncate px-1">{stage.name}</span>
        )}
        <span className="ml-auto text-muted-foreground">{leads.length}</span>
      </div>
      {editor}
      <div className="flex max-h-[calc(100vh-260px)] min-h-24 flex-col gap-2 overflow-y-auto">
        {leads.map((l) => <DraggableLead key={l._id} lead={l} onOpen={() => onOpen(l._id)} />)}
      </div>
    </div>
  );
}

/** Tipo, propostas e exclusão. */
function StageDialog({ stage, stages, onSave, onClose }: {
  stage: Stage; stages: Stage[]; onSave: (next: Stage[], moves?: Record<string, string>) => void; onClose: () => void;
}) {
  const others = stages.filter((s) => s.key !== stage.key);
  const [kind, setKind] = useState<string>(stage.kind);
  const [proposal, setProposal] = useState(!!stage.proposal);
  const [target, setTarget] = useState(others[0]?.key ?? "");

  return (
    <Modal open onClose={onClose} title={`Etapa ${stage.name}`}>
      <Field label="Tipo"><Select options={STAGE_KINDS} value={kind} onChange={(e) => setKind(e.target.value)} /></Field>
      {kind === "open" && (
        <label className="flex items-center gap-2 text-sm">
          <input type="checkbox" checked={proposal} onChange={(e) => setProposal(e.target.checked)} /> Recebe o cliente quando uma proposta é registrada
        </label>
      )}
      <Btn onClick={() => onSave(stages.map((s) => {
        if (s.key === stage.key) return { ...s, kind: kind as Stage["kind"], proposal: kind === "open" && proposal };
        return proposal ? { ...s, proposal: false } : s;
      }))}>Salvar</Btn>
      <div className="space-y-2 border-t border-border pt-3">
        <Field label="Excluir: os atendimentos desta etapa vão para">
          <Select value={target} onChange={(e) => setTarget(e.target.value)} options={Object.fromEntries(others.map((s) => [s.key, s.name]))} />
        </Field>
        <Btn variant="danger" onClick={() => confirm(`Excluir a etapa "${stage.name}"?`) && onSave(others, { [stage.key]: target })}>Excluir etapa</Btn>
      </div>
    </Modal>
  );
}

export function FunnelBoard({ leads, manager, onOpen }: { leads: Lead[]; manager: boolean; onOpen: (id: string) => void }) {
  const { active, entry } = useStages();
  const client = useQueryClient();
  const [dragging, setDragging] = useState<string | null>(null);
  const [editing, setEditing] = useState<string | null>(null);
  const [dialog, setDialog] = useState<string | null>(null);
  const [lostLead, setLostLead] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  // A distância mínima deixa o clique abrir o painel (ou o editor) sem virar arrasto.
  const sensors = useSensors(useSensor(PointerSensor, { activationConstraint: { distance: 6 } }));
  const known = new Set(active.map((s) => s.key));
  const stageOf = (l: Lead) => (known.has(l.status) ? l.status : entry);

  async function persist(next: Draft[], moves?: Record<string, string>) {
    if (saving) return;
    setSaving(true);
    setEditing(null);
    setDialog(null);
    // Mostra na hora; se o servidor recusar, a recarga volta ao que estava.
    if (next.every((s) => s.key)) client.setQueryData(["getStages", {}], { stages: next });
    try {
      const out = await mutate<{ stages: Stage[] }>("imob:saveStages", { stages: next, moves });
      client.setQueryData(["getStages", {}], out);
      const created = next.some((s) => !s.key) && out.stages.find((s) => !s.removed && !known.has(s.key));
      if (created) setEditing(created.key);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Não foi possível salvar o funil.");
    }
    await client.invalidateQueries();
    setSaving(false);
  }

  function add() {
    const firstClosed = active.findIndex((s) => s.kind !== "open");
    const next: Draft[] = [...active];
    next.splice(firstClosed < 0 ? next.length : firstClosed, 0, { name: "Nova etapa", color: STAGE_COLORS[active.length % STAGE_COLORS.length], kind: "open" });
    void persist(next);
  }

  async function onDragEnd({ active: item, over }: DragEndEvent) {
    setDragging(null);
    const id = String(item.id);
    const target = over ? String(over.id) : null;
    if (!target) return;

    if (id.startsWith("col:")) {
      const from = active.findIndex((s) => `col:${s.key}` === id);
      const to = active.findIndex((s) => s.key === target);
      if (from < 0 || to < 0 || from === to) return;
      const next = [...active];
      next.splice(to, 0, ...next.splice(from, 1));
      void persist(next);
      return;
    }

    const lead = leads.find((l) => l._id === id);
    if (!lead || lead.status === target) return;
    client.setQueryData<Lead[]>(["listLeads", {}], (old) => old?.map((l) => (l._id === lead._id ? { ...l, status: target } : l)));
    try {
      await mutate("imob:updateLead", { id: lead._id, status: target });
      if (active.find((s) => s.key === target)?.kind === "lost") setLostLead(lead._id);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Não foi possível mover.");
    }
    await client.invalidateQueries();
  }

  const card = leads.find((l) => l._id === dragging);
  const column = active.find((s) => `col:${s.key}` === dragging);
  const inDialog = active.find((s) => s.key === dialog);

  return (
    <DndContext sensors={sensors} onDragStart={(e) => setDragging(String(e.active.id))} onDragEnd={onDragEnd} onDragCancel={() => setDragging(null)}>
      <div className="flex items-start gap-3 overflow-x-auto pb-2">
        {active.map((s) => (
          <Column key={s.key} stage={s} manager={manager} onOpen={onOpen} leads={leads.filter((l) => stageOf(l) === s.key)}
            onEdit={() => setEditing(s.key)}
            editor={editing === s.key && (
              <QuickEdit stage={s} onClose={() => setEditing(null)} onMore={() => { setEditing(null); setDialog(s.key); }}
                onSave={(saved) => void persist(active.map((x) => (x.key === saved.key ? saved : x)))} />
            )} />
        ))}
        {manager && (
          <Btn variant="ghost" className="shrink-0 whitespace-nowrap" loading={saving} onClick={add}><Plus className="size-4" /> Nova etapa</Btn>
        )}
      </div>
      <DragOverlay>
        {card && <LeadCard lead={card} dragging />}
        {column && <div className="rounded-xl border border-border bg-card px-3 py-2 text-sm font-semibold shadow-2xl" style={{ borderTopColor: column.color, borderTopWidth: 4 }}>{column.name}</div>}
      </DragOverlay>
      <Modal open={!!lostLead} onClose={() => setLostLead(null)} title="Por que o atendimento foi perdido?">
        <Select placeholder="Escolha o motivo" value="" options={LOST_REASONS} onChange={async (e) => {
          const id = lostLead;
          const lostReason = e.target.value;
          setLostLead(null);
          if (!id || !lostReason) return;
          try {
            await mutate("imob:updateLead", { id, lostReason });
          } catch (err) {
            toast.error(err instanceof Error ? err.message : "Não foi possível salvar o motivo.");
          }
          await client.invalidateQueries();
        }} />
      </Modal>
      {inDialog && <StageDialog key={inDialog.key} stage={inDialog} stages={active} onClose={() => setDialog(null)} onSave={(next, moves) => void persist(next, moves)} />}
    </DndContext>
  );
}
