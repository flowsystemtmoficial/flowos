"use client";

// Quadro por prazo: arrastar um cartão para outra coluna reagenda a tarefa.
import { DndContext, DragOverlay, PointerSensor, useDraggable, useDroppable, useSensor, useSensors, type DragEndEvent } from "@dnd-kit/core";
import { Star } from "lucide-react";
import { useState } from "react";
import { dueOf, today } from "@/lib/gestao/tasks";
import { cn } from "@/lib/utils";
import { Pill } from "@/components/imobgrowth/app/ui";
import { ENERGIAS, PRIORIDADES, type Task } from "./TaskModal";
import { addDays, byDue, dueLabel } from "./dates";

type ColumnKey = "atrasadas" | "hoje" | "semana" | "depois" | "semPrazo";

/** `drop` = daqui a quantos dias fica o prazo de quem é solto na coluna; sem isso a coluna não recebe cartões. */
const COLUMNS: { key: ColumnKey; label: string; color: string; drop?: number }[] = [
  { key: "atrasadas", label: "Atrasadas", color: "#F87171" },
  { key: "hoje", label: "Hoje", color: "#F5B942", drop: 0 },
  { key: "semana", label: "Próximos 7 dias", color: "#38BDF8", drop: 1 },
  { key: "depois", label: "Depois", color: "#A78BFA", drop: 8 },
  { key: "semPrazo", label: "Sem prazo", color: "#94A3B8" },
];
const PRIO_COLORS: Record<string, string> = { alta: "#F87171", media: "#F5B942", baixa: "#38BDF8" };

const columnOf = (t: Task): ColumnKey => {
  if (t.atrasada) return "atrasadas";
  const due = dueOf(t);
  if (!due) return "semPrazo";
  if (due <= today()) return "hoje";
  return due <= addDays(today(), 7) ? "semana" : "depois";
};

type Actions = {
  busy: boolean;
  onDone: (t: Task, done: boolean) => void;
  onVital: (t: Task, on: boolean) => void;
  onSchedule: (t: Task, date: string) => void;
  onOpen: (t: Task) => void;
};

function TaskCard({ task: t, busy, onDone, onVital, onSchedule, onOpen, dragging }: Actions & { task: Task; dragging?: boolean }) {
  const due = dueOf(t);
  const shortcuts = [["Hoje", today()], ["Amanhã", addDays(today(), 1)]].filter(([, date]) => date !== due);
  return (
    <div className={cn("rounded-xl border border-l-4 border-border bg-card p-3 transition hover:border-primary/60", dragging && "rotate-2 shadow-2xl")}
      style={{ borderLeftColor: PRIO_COLORS[t.prioridade ?? ""] }}>
      <div className="flex items-start gap-2">
        <input type="checkbox" className="mt-0.5 size-4 shrink-0 cursor-pointer" aria-label={`Concluir ${t.titulo}`} checked={!!t.feitaEm}
          disabled={busy} onChange={(e) => onDone(t, e.target.checked)} />
        <button type="button" className="min-w-0 flex-1 cursor-pointer text-left" onClick={() => onOpen(t)}>
          <div className="text-sm font-semibold break-words">{t.titulo}</div>
          {t.primeiroPasso && <div className="mt-0.5 line-clamp-2 text-xs text-muted-foreground">→ {t.primeiroPasso}</div>}
        </button>
        <button type="button" disabled={busy} onClick={() => onVital(t, !t.top3)} aria-pressed={!!t.top3}
          aria-label={t.top3 ? "Tirar das vitais" : "Marcar como vital"} title={t.top3 ? "Tirar das vitais" : "Marcar como vital"}
          className="shrink-0 cursor-pointer text-muted-foreground hover:text-[#F5B942] disabled:opacity-50">
          <Star className={cn("size-4", t.top3 && "fill-[#F5B942] text-[#F5B942]")} />
        </button>
      </div>
      <div className="mt-2 flex flex-wrap items-center gap-1">
        {due && <Pill color={t.atrasada ? "#F87171" : undefined}>{[dueLabel(t), t.horario].filter(Boolean).join(" ")}</Pill>}
        {t.prioridade && <Pill>{PRIORIDADES[t.prioridade as keyof typeof PRIORIDADES]}</Pill>}
        {!!t.tempoEsperado && <Pill>{t.tempoEsperado} min</Pill>}
        {t.energia && <Pill>{ENERGIAS[t.energia as keyof typeof ENERGIAS]}</Pill>}
        {t.responsavel && <Pill>{t.responsavel}</Pill>}
      </div>
      {!!shortcuts.length && (
        <div className="mt-2 flex gap-3 text-[11px] font-semibold text-muted-foreground">
          {shortcuts.map(([label, date]) => (
            <button key={label} type="button" disabled={busy} onClick={() => onSchedule(t, date)} className="cursor-pointer hover:text-primary disabled:opacity-50">
              → {label}
            </button>
          ))}
        </div>
      )}
    </div>
  );
}

function DraggableCard(props: Actions & { task: Task }) {
  const { setNodeRef, listeners, isDragging } = useDraggable({ id: props.task._id });
  return (
    <div ref={setNodeRef} {...listeners} className={cn(isDragging && "opacity-30")}>
      <TaskCard {...props} />
    </div>
  );
}

function Column({ column, tasks, ...actions }: Actions & { column: (typeof COLUMNS)[number]; tasks: Task[] }) {
  const { setNodeRef, isOver } = useDroppable({ id: column.key, disabled: column.drop === undefined });
  return (
    <section ref={setNodeRef} aria-label={column.label}
      className={cn("flex flex-col rounded-2xl border border-transparent border-t-4 bg-muted/40 p-2 md:w-64 md:flex-1 md:shrink-0",
        !tasks.length && "hidden md:flex", isOver && "border-primary bg-primary/10")}
      style={{ borderTopColor: column.color }}>
      <h2 className="flex items-center justify-between px-1 pb-2 text-sm font-bold">
        {column.label}
        <span className="rounded-full px-2 text-xs" style={{ color: column.color, backgroundColor: `${column.color}22` }}>{tasks.length}</span>
      </h2>
      <div className="flex min-h-24 flex-1 flex-col gap-2">
        {tasks.map((t) => <DraggableCard key={t._id} task={t} {...actions} />)}
        {!tasks.length && (
          <p className="m-auto px-2 text-center text-xs text-muted-foreground">
            {column.key === "atrasadas" ? "Nada atrasado" : column.drop === undefined ? "Vazio" : "Arraste para cá"}
          </p>
        )}
      </div>
    </section>
  );
}

export function TaskBoard({ tasks, ...actions }: Actions & { tasks: Task[] }) {
  const [dragging, setDragging] = useState<string | null>(null);
  // A distância mínima deixa o clique abrir a tarefa sem virar arrasto.
  const sensors = useSensors(useSensor(PointerSensor, { activationConstraint: { distance: 6 } }));
  const sorted = [...tasks].sort(byDue);
  const card = tasks.find((t) => t._id === dragging);

  const onDragEnd = ({ active, over }: DragEndEvent) => {
    setDragging(null);
    const task = tasks.find((t) => t._id === String(active.id));
    const column = COLUMNS.find((c) => c.key === over?.id);
    if (!task || column?.drop === undefined || columnOf(task) === column.key) return;
    actions.onSchedule(task, addDays(today(), column.drop));
  };

  return (
    <DndContext sensors={sensors} onDragStart={(e) => setDragging(String(e.active.id))} onDragEnd={onDragEnd} onDragCancel={() => setDragging(null)}>
      <div className="flex flex-col gap-3 md:flex-row md:overflow-x-auto md:pb-2">
        {COLUMNS.map((c) => <Column key={c.key} column={c} tasks={sorted.filter((t) => columnOf(t) === c.key)} {...actions} />)}
      </div>
      <DragOverlay>{card && <TaskCard task={card} {...actions} dragging />}</DragOverlay>
    </DndContext>
  );
}
