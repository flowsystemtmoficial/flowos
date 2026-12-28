"use client";

// Tarefas do ImobGrowth dentro das Tarefas Vitais do Triforce (projeto com a palavra-chave ou nota com a tag).
import { useQueryClient } from "@tanstack/react-query";
import { ListChecks, Plus } from "lucide-react";
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { useAln } from "@/lib/gestao/queries";
import { TAG, addTag, day, isImobTask, isOpen, ownProject, statusOf, today } from "@/lib/gestao/tasks";
import { Btn, Card, Empty, Modal, Page, QueryState, Select, inputClass } from "@/components/imobgrowth/app/ui";
import { Chips } from "./parts";
import { MissionPanel } from "./tasks/MissionPanel";
import { TaskBoard } from "./tasks/TaskBoard";
import { TaskModal, type Data, type Task } from "./tasks/TaskModal";
import { addDays } from "./tasks/dates";
import { P } from "@/lib/gestao/product";

const DUE_OPTIONS = { hoje: "Para hoje", amanha: "Para amanhã", sem: "Sem prazo" };
const brDay = (v: string) => v.split("-").reverse().join("/");

export function TasksScreen() {
  const q = useAln<Data>("listTarefas");
  const client = useQueryClient();
  const [view, setView] = useState("quadro");
  const [search, setSearch] = useState("");
  const [project, setProject] = useState("");
  const [title, setTitle] = useState("");
  const [dueChoice, setDueChoice] = useState("hoje");
  const [editing, setEditing] = useState<Task | "new" | null>(null);
  const [linking, setLinking] = useState(false);
  const { busy, run } = useAction();

  const tasks = q.data?.tarefas ?? [];
  const projects = q.data?.opcoes?.projetos ?? [];
  const own = ownProject(projects);
  const target = project || own?._id;
  const isOurs = (t: Task) => (project ? t.projectId === project : isImobTask(t, own));
  const scoped = tasks.filter(isOurs);
  const matches = (t: Task) => (t.titulo ?? "").toLowerCase().includes(search.trim().toLowerCase());
  const open = scoped.filter(isOpen);
  const done = scoped.filter((t) => t.feitaEm).sort((a, b) => (b.feitaEm ?? "").localeCompare(a.feitaEm ?? ""));
  const cancelled = scoped.filter((t) => !t.feitaEm && statusOf(t) === "cancelado");
  const doneByDay = [...new Set(done.filter(matches).map((t) => day(t.feitaEm)))];

  const quickCreate = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!title.trim()) return;
    const dataPrevista = dueChoice === "hoje" ? today() : dueChoice === "amanha" ? addDays(today(), 1) : null;
    const ok = await run(async () => {
      await mutate("alinhamento:addRegistro", {
        tipo: "tarefa", titulo: title.trim(), vital: true, tipoTarefa: "operacional", statusTarefa: "a_fazer",
        ...(dataPrevista ? { dataPrevista } : {}),
        ...(target ? { projectId: target } : { notaRapida: TAG }),
      });
      return true;
    }, "Tarefa criada e sincronizada com o Triforce!");
    if (ok) setTitle("");
  };

  const update = (t: Task, fields: object, message: string) =>
    run(async () => (await mutate("alinhamento:updateRegistro", { tipo: "tarefa", id: t._id, ...fields }), true), message);

  const link = (t: Task) =>
    // Tarefa de outro projeto só ganha a hashtag, para não sumir de lá (a não ser que o projeto tenha sido escolhido no filtro).
    update(t, target && (project || !t.projectId) ? { projectId: target } : { notaRapida: addTag(t.notaRapida ?? "", TAG) },
      `Tarefa vinculada ao ${P.name}.`);

  const setDone = (t: Task, value: boolean) =>
    void run(() => mutate("alinhamento:marcarHoje", { taskId: t._id, feito: value }), value ? "Tarefa concluída." : "Tarefa reaberta.");

  const setVital = (t: Task, on: boolean) => void update(t, { top3: on }, on ? "Entrou nas vitais." : "Saiu das vitais.");

  const schedule = async (t: Task, date: string) => {
    // O cartão muda de coluna na hora; se o servidor recusar, a recarga volta ao que estava.
    client.setQueryData<Data>(["alinhamento", "listTarefas", {}], (old) => old && {
      ...old,
      tarefas: old.tarefas?.map((x) => (x._id === t._id ? { ...x, dataPrevista: date, prazo: date, atrasada: date < today() } : x)),
    });
    const ok = await update(t, { dataPrevista: date }, `Reagendada para ${brDay(date)}.`);
    if (!ok) await client.invalidateQueries();
  };

  return (
    <Page title={`${P.name} · Tarefas`} subtitle="Sincronizado com as Tarefas Vitais do Triforce"
      actions={<Btn onClick={() => setEditing("new")}><Plus className="size-4" /> Nova tarefa</Btn>}>
      <QueryState q={q} />
      {q.data && (
        // O espaço embaixo evita que o botão do copiloto cubra o último cartão.
        <div className="space-y-4 pb-20">
          <MissionPanel tasks={tasks} isOurs={isOurs} busy={busy} onDone={setDone} onVital={setVital} onOpen={setEditing} />

          <div className="flex flex-wrap items-center justify-between gap-2">
            <Chips options={{ quadro: `Quadro (${open.length})`, feitas: `Feitas (${done.length})` }} value={view} onChange={setView} />
            <div className="flex flex-wrap gap-2">
              <input type="search" className={`${inputClass} !w-48`} placeholder="Buscar tarefa…" aria-label="Buscar tarefa"
                value={search} onChange={(e) => setSearch(e.target.value)} />
              <Select aria-label="Projeto" className="!w-56" placeholder={`Projeto do ${P.name}`} value={project} onChange={(e) => setProject(e.target.value)}
                options={Object.fromEntries(projects.map((p) => [p._id, p.titulo ?? p._id]))} />
              <Btn variant="ghost" onClick={() => setLinking(true)}>Vincular existente</Btn>
            </div>
          </div>

          <form className="flex flex-wrap gap-2" onSubmit={quickCreate}>
            <input className={`${inputClass} min-w-48 flex-1`} placeholder="Nova tarefa rápida… (Enter para criar)" aria-label="Nova tarefa rápida"
              value={title} onChange={(e) => setTitle(e.target.value)} />
            <Select aria-label="Prazo da nova tarefa" className="!w-40" options={DUE_OPTIONS} value={dueChoice} onChange={(e) => setDueChoice(e.target.value)} />
            <Btn type="submit" loading={busy}>Criar</Btn>
          </form>

          {!scoped.length ? (
            <Card className="flex flex-col items-center gap-3 py-10 text-center">
              <ListChecks className="size-10 text-primary" />
              <p className="text-sm text-muted-foreground">Nenhuma tarefa do {P.name} ainda. Comece pela que mais aproxima a próxima venda.</p>
              <Btn onClick={() => setEditing("new")}>Criar primeira tarefa</Btn>
            </Card>
          ) : view === "quadro" ? (
            <TaskBoard tasks={open.filter(matches)} busy={busy} onDone={setDone} onVital={setVital} onSchedule={(t, date) => void schedule(t, date)}
              onOpen={setEditing} />
          ) : (
            <>
              {!doneByDay.length && !cancelled.some(matches) && <Empty>Nenhuma tarefa concluída ainda.</Empty>}
              {doneByDay.map((d) => (
                <HistoryGroup key={d} title={d === today() ? "Hoje" : brDay(d)} tasks={done.filter((t) => day(t.feitaEm) === d && matches(t))}
                  busy={busy} onDone={setDone} onOpen={setEditing} />
              ))}
              {cancelled.some(matches) && (
                <HistoryGroup title="Canceladas" tasks={cancelled.filter(matches)} busy onDone={setDone} onOpen={setEditing} />
              )}
            </>
          )}
        </div>
      )}
      <Modal open={linking} onClose={() => setLinking(false)} title={`Vincular tarefa do Triforce ao ${P.name}`} wide>
        <div className="space-y-2">
          {!tasks.some((t) => isOpen(t) && !isOurs(t)) && <Empty>Não há tarefa aberta fora do {P.name}.</Empty>}
          {tasks.filter((t) => isOpen(t) && !isOurs(t)).map((t) => (
            <div key={t._id} className="flex items-center justify-between gap-2 text-sm">
              <span>{t.titulo}<span className="text-muted-foreground">{t.projetoTitulo ? ` · ${t.projetoTitulo}` : ""}</span></span>
              <Btn variant="ghost" disabled={busy} onClick={() => void link(t)}>Vincular</Btn>
            </div>
          ))}
        </div>
      </Modal>
      {editing && <TaskModal task={editing === "new" ? null : editing} data={q.data} target={target} onClose={() => setEditing(null)} />}
    </Page>
  );
}

function HistoryGroup({ title, tasks, busy, onDone, onOpen }: {
  title: string; tasks: Task[]; busy: boolean; onDone: (t: Task, done: boolean) => void; onOpen: (t: Task) => void;
}) {
  return (
    <Card className="space-y-2">
      <h2 className="font-bold">{title} ({tasks.length})</h2>
      {tasks.map((t) => (
        <div key={t._id} className="flex items-center gap-3 border-t border-border pt-2">
          <input type="checkbox" className="size-4" aria-label={`Reabrir ${t.titulo}`} checked={!!t.feitaEm} disabled={busy}
            onChange={(e) => onDone(t, e.target.checked)} />
          <button type="button" className="min-w-0 flex-1 cursor-pointer text-left text-sm text-muted-foreground line-through" onClick={() => onOpen(t)}>
            {t.titulo}
          </button>
        </div>
      ))}
    </Card>
  );
}
