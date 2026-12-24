"use client";

import Link from "next/link";
import { useState } from "react";
import { useAction, useTasks } from "@/lib/imob-app/queries";
import { dateTime, type Task } from "@/lib/imob-app/types";
import { TaskForm } from "./TaskForm";
import { Btn, Card, Empty, Page, Pill, QueryState } from "./ui";

export default function AgendaScreen() {
  const tasks = useTasks();
  const { save } = useAction();
  const [adding, setAdding] = useState(false);
  const [now] = useState(() => new Date());
  const tomorrow = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1).getTime();
  const all = tasks.data ?? [];
  const groups: [string, Task[]][] = [
    ["Atrasados", all.filter((t) => t.dueAt < now.getTime())],
    ["Hoje", all.filter((t) => t.dueAt >= now.getTime() && t.dueAt < tomorrow)],
    ["Próximos", all.filter((t) => t.dueAt >= tomorrow)],
  ];
  return (
    <Page title="Agenda" subtitle="Visitas e retornos em aberto" actions={<Btn onClick={() => setAdding(true)}>Agendar</Btn>}>
      <QueryState q={tasks} />
      {tasks.data?.length === 0 && <Empty>Abra um atendimento e use “Agendar” para marcar uma visita ou um retorno.</Empty>}
      <div className="grid gap-4 lg:grid-cols-3">
        {groups.filter(([, list]) => list.length).map(([label, list]) => (
          <div key={label} className="space-y-2">
            <h2 className="text-sm font-semibold">{label} ({list.length})</h2>
            {list.map((t) => (
              <Card key={t._id} className="space-y-2 p-3">
                <div className="flex items-center justify-between gap-2">
                  <Pill color={t.kind === "visit" ? "#A78BFA" : "#38BDF8"}>{t.kind === "visit" ? "Visita" : "Retorno"}</Pill>
                  <span className="text-xs text-muted-foreground">{dateTime(t.dueAt)}</span>
                </div>
                <p className="text-sm font-semibold">{t.title}</p>
                <p className="text-xs text-muted-foreground">{[t.leadName, t.propertyTitle].filter(Boolean).join(" · ")}</p>
                <div className="flex gap-2">
                  <Btn variant="ghost" onClick={() => void save("setTaskDone", { id: t._id }, "Concluído")}>Concluir</Btn>
                  {t.leadId && <Link href={`/painel/atendimentos?lead=${t.leadId}`} className="self-center text-sm font-semibold text-primary">Abrir ficha</Link>}
                </div>
              </Card>
            ))}
          </div>
        ))}
      </div>
      {adding && <TaskForm onClose={() => setAdding(false)} />}
    </Page>
  );
}
