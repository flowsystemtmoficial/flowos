"use client";

// Topo da tela de Tarefas: as vitais do momento e o placar da semana.
import { Check, Flame, Star, X } from "lucide-react";
import { day, dueOf, isOpen, today } from "@/lib/gestao/tasks";
import { cn } from "@/lib/utils";
import { Btn, Card, Select } from "@/components/imobgrowth/app/ui";
import type { Task } from "./TaskModal";
import { addDays, dueLabel, urgency } from "./dates";

const VITAL = "#F5B942";

export function MissionPanel({
  tasks, isOurs, busy, onDone, onVital, onOpen,
}: {
  tasks: Task[];
  isOurs: (t: Task) => boolean;
  busy: boolean;
  onDone: (t: Task, done: boolean) => void;
  onVital: (t: Task, on: boolean) => void;
  onOpen: (t: Task) => void;
}) {
  const now = today();
  const scoped = tasks.filter(isOurs);
  const open = scoped.filter(isOpen);
  // O limite de 3 vale para o Triforce inteiro, por isso as vitais de outros projetos também ocupam vaga.
  const vitals = tasks.filter((t) => t.top3 && isOpen(t));
  const mine = vitals.filter(isOurs);
  const others = vitals.length - mine.length;
  const taken = Math.min(others, Math.max(0, 3 - mine.length));
  const free = Math.max(0, 3 - mine.length - taken);
  const candidates = open.filter((t) => !t.top3).sort(urgency);

  const doneToday = scoped.filter((t) => day(t.feitaEm) === now).length;
  const openToday = open.filter((t) => t.top3 || (!!dueOf(t) && dueOf(t) <= now)).length;
  const late = open.filter((t) => t.atrasada).length;
  const headline = late
    ? `Limpe ${late} ${late === 1 ? "atrasada" : "atrasadas"} antes de avançar`
    : doneToday && !openToday
      ? "Dia vencido. Tudo de hoje entregue."
      : free && candidates.length
        ? "Escolha o que decide o seu dia"
        : openToday
          ? "Foco nas vitais até zerar"
          : "Nada para hoje. Puxe algo do quadro.";

  const days = Array.from({ length: 7 }, (_, i) => addDays(now, i - 6));
  const perDay = days.map((d) => scoped.filter((t) => day(t.feitaEm) === d));
  const week = perDay.flat();
  const xp = week.reduce((sum, t) => sum + (t.xpGanho ?? 0), 0);
  const peak = Math.max(1, ...perDay.map((list) => list.length));

  // Sequência de dias com entrega; um hoje ainda sem entrega não quebra a corrente.
  const doneDays = new Set(scoped.map((t) => day(t.feitaEm)).filter(Boolean));
  let streak = 0;
  for (let d = doneDays.has(now) ? now : addDays(now, -1); doneDays.has(d); d = addDays(d, -1)) streak++;

  const total = doneToday + openToday;
  const ratio = total ? doneToday / total : 0;

  return (
    <div className="grid gap-3 xl:grid-cols-[1fr_20rem]">
      <Card className="relative overflow-hidden bg-gradient-to-br from-primary/15 via-card to-card">
        <div className="text-[11px] font-bold uppercase tracking-widest text-primary">Missão de hoje</div>
        <h2 className="mt-1 text-lg font-bold tracking-tight">{headline}</h2>
        <div className="mt-3 grid gap-3 md:grid-cols-3">
          {mine.map((t, i) => (
            <div key={t._id} className="flex flex-col rounded-xl border bg-background/70 p-3" style={{ borderColor: `${VITAL}66` }}>
              <div className="flex items-center justify-between">
                <span className="text-2xl font-black leading-none" style={{ color: VITAL }}>{i + 1}</span>
                <button type="button" disabled={busy} onClick={() => onVital(t, false)} aria-label={`Tirar ${t.titulo} das vitais`}
                  className="cursor-pointer rounded p-1 text-muted-foreground hover:bg-muted hover:text-foreground disabled:opacity-50">
                  <X className="size-3.5" />
                </button>
              </div>
              <button type="button" onClick={() => onOpen(t)} className="mt-2 flex-1 cursor-pointer text-left">
                <div className="line-clamp-2 text-sm font-semibold">{t.titulo}</div>
                {t.primeiroPasso && <div className="mt-1 line-clamp-2 text-xs text-muted-foreground">→ {t.primeiroPasso}</div>}
                <div className={cn("mt-1 text-xs", t.atrasada ? "text-red-400" : "text-muted-foreground")}>
                  {[dueLabel(t), t.tempoEsperado && `${t.tempoEsperado} min`].filter(Boolean).join(" · ")}
                </div>
              </button>
              <Btn variant="ghost" className="mt-3 w-full py-1.5" disabled={busy} onClick={() => onDone(t, true)}>
                <Check className="size-4" /> Concluir
              </Btn>
            </div>
          ))}
          {Array.from({ length: taken }, (_, i) => (
            <div key={`other-${i}`} className="flex min-h-36 flex-col items-center justify-center gap-2 rounded-xl border border-dashed border-border p-3 text-center text-xs text-muted-foreground">
              <Star className="size-5" />
              Vaga ocupada em outro projeto do Triforce
            </div>
          ))}
          {Array.from({ length: free }, (_, i) => (
            <div key={`free-${i}`} className="flex min-h-36 flex-col items-center justify-center gap-2 rounded-xl border border-dashed border-primary/40 p-3 text-center">
              <span className="text-2xl font-black leading-none text-muted-foreground">{mine.length + taken + i + 1}</span>
              {candidates.length ? (
                <Select aria-label="Escolher tarefa vital" placeholder="+ Escolher vital" value="" disabled={busy}
                  onChange={(e) => {
                    const picked = candidates.find((t) => t._id === e.target.value);
                    if (picked) onVital(picked, true);
                  }}
                  options={Object.fromEntries(candidates.map((t, n) => [t._id, `${n === 0 ? "Sugestão: " : ""}${t.titulo ?? "Tarefa"}`]))} />
              ) : (
                <span className="text-xs text-muted-foreground">Vaga livre</span>
              )}
            </div>
          ))}
        </div>
      </Card>

      <Card className="flex flex-col gap-3">
        <div className="flex items-center gap-3">
          <svg viewBox="0 0 36 36" className="size-20 shrink-0 -rotate-90" role="img" aria-label={`${doneToday} de ${total} tarefas de hoje feitas`}>
            <circle cx="18" cy="18" r="15.9155" fill="none" strokeWidth="3" className="stroke-muted" />
            {ratio > 0 && (
              <circle cx="18" cy="18" r="15.9155" fill="none" strokeWidth="3" strokeLinecap="round"
                stroke={ratio === 1 ? "#10B981" : "currentColor"} className="text-primary" strokeDasharray={`${ratio * 100} 100`} />
            )}
          </svg>
          <div>
            <div className="text-2xl font-black">{doneToday}<span className="text-sm font-semibold text-muted-foreground">/{total} hoje</span></div>
            <div className="flex items-center gap-1 text-xs text-muted-foreground">
              <Flame className={cn("size-3.5", streak > 0 && "text-orange-400")} />
              {streak} {streak === 1 ? "dia seguido" : "dias seguidos"}
            </div>
          </div>
        </div>
        <div className="flex h-20 items-end gap-1.5">
          {days.map((d, i) => (
            <div key={d} className="flex h-full flex-1 flex-col items-center justify-end gap-1" title={`${perDay[i].length} em ${d.split("-").reverse().join("/")}`}>
              <div className={cn("w-full rounded-t", d === now ? "bg-primary" : "bg-primary/35")}
                style={{ height: `${Math.max(4, (perDay[i].length / peak) * 100)}%` }} />
              <span className="text-[10px] uppercase text-muted-foreground">{"DSTQQSS"[new Date(`${d}T12:00:00`).getDay()]}</span>
            </div>
          ))}
        </div>
        <div className="flex justify-between text-xs text-muted-foreground">
          <span><b className="text-foreground">{week.length}</b> {week.length === 1 ? "feita" : "feitas"} em 7 dias</span>
          <span><b className="text-foreground">{xp}</b> XP</span>
        </div>
      </Card>
    </div>
  );
}
