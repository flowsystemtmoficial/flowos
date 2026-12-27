"use client";

// Quadro por status: arrastar o card muda a etapa do lead.
import { DndContext, DragOverlay, MouseSensor, TouchSensor, useDraggable, useDroppable, useSensor, useSensors, type DragEndEvent } from "@dnd-kit/core";
import { useState } from "react";
import { cn } from "@/lib/utils";
import { TIER_COLOR } from "../maps/lead";
import { STATUS, STATUS_COLOR, isDue, lastTouch, type Lead, type Status } from "./rules";

function LeadCard({ lead, onOpen, dragging }: { lead: Lead; onOpen?: () => void; dragging?: boolean }) {
  return (
    <button type="button" onClick={onOpen}
      className={cn("w-full cursor-grab rounded-xl border border-border bg-card p-2.5 text-left hover:border-primary", dragging && "rotate-2 cursor-grabbing shadow-2xl")}>
      <span className="flex items-start justify-between gap-2">
        <span className="text-sm font-semibold leading-snug">{lead.name}</span>
        <span className="text-xs font-bold tabular-nums" style={{ color: TIER_COLOR[lead.tier] }}>{lead.score}</span>
      </span>
      <span className={cn("mt-1 block text-[11px]", isDue(lead) ? "font-semibold text-amber-500" : "text-muted-foreground")}>
        {isDue(lead) ? "retornar hoje" : lastTouch(lead)}
      </span>
    </button>
  );
}

function DraggableCard({ lead, onOpen }: { lead: Lead; onOpen: () => void }) {
  const { setNodeRef, listeners, attributes, isDragging } = useDraggable({ id: lead.id });
  return (
    <div ref={setNodeRef} {...listeners} {...attributes} className={cn(isDragging && "opacity-30")}>
      <LeadCard lead={lead} onOpen={onOpen} />
    </div>
  );
}

function Column({ status, leads, onOpen }: { status: Status; leads: Lead[]; onOpen: (id: string) => void }) {
  const { setNodeRef, isOver } = useDroppable({ id: status });
  return (
    <section ref={setNodeRef} className={cn("w-64 shrink-0 rounded-2xl border border-t-4 border-border bg-muted/30 p-2", isOver && "bg-primary/10")}
      style={{ borderTopColor: STATUS_COLOR[status] }}>
      <h3 className="flex justify-between px-1 pb-2 text-sm font-bold">
        {STATUS[status]} <span className="text-muted-foreground">{leads.length}</span>
      </h3>
      <div className="max-h-[32rem] min-h-24 space-y-2 overflow-y-auto">
        {leads.map((l) => <DraggableCard key={l.id} lead={l} onOpen={() => onOpen(l.id)} />)}
      </div>
    </section>
  );
}

export function Board({ leads, onMove, onOpen }: { leads: Lead[]; onMove: (lead: Lead, status: Status) => void; onOpen: (id: string) => void }) {
  const [dragging, setDragging] = useState<string | null>(null);
  // No toque, segurar para arrastar; deslizar continua rolando o quadro.
  const sensors = useSensors(
    useSensor(MouseSensor, { activationConstraint: { distance: 6 } }),
    useSensor(TouchSensor, { activationConstraint: { delay: 200, tolerance: 8 } }),
  );
  const card = leads.find((l) => l.id === dragging);

  const drop = ({ active, over }: DragEndEvent) => {
    setDragging(null);
    const lead = leads.find((l) => l.id === active.id);
    const status = over?.id as Status | undefined;
    if (lead && status && status !== lead.status) onMove(lead, status);
  };

  return (
    <DndContext sensors={sensors} onDragStart={(e) => setDragging(String(e.active.id))} onDragEnd={drop} onDragCancel={() => setDragging(null)}>
      <div className="flex items-start gap-3 overflow-x-auto pb-2">
        {(Object.keys(STATUS) as Status[]).map((s) => <Column key={s} status={s} leads={leads.filter((l) => l.status === s)} onOpen={onOpen} />)}
      </div>
      <DragOverlay>{card && <LeadCard lead={card} dragging />}</DragOverlay>
    </DndContext>
  );
}
