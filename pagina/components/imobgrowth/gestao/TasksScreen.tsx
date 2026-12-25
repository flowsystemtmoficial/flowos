"use client";

// Tarefas do ImobGrowth dentro das Tarefas Vitais do Triforce (projeto com a palavra-chave ou nota com a tag).
import { useState } from "react";
import { toast } from "sonner";
import { mutate, uploadImage } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { useAln } from "@/lib/imob-gestao/queries";
import { TAG, day, dueOf, isImobTask, isOpen, ownProject, statusOf, today } from "@/lib/imob-gestao/tasks";
import { cn } from "@/lib/utils";
import { Btn, Card, Empty, Field, Modal, Page, Pill, QueryState, Select, inputClass } from "../app/ui";
import { Chips, Kpi } from "./parts";

const STATUS = { a_fazer: "A fazer", em_andamento: "Em andamento", aguardando: "Aguardando", feito: "Feito", cancelado: "Cancelado" };
const TIPOS = { tarefa: "Tarefa", conteudo: "Conteúdo", reuniao: "Reunião", sprint: "Sprint", consultoria: "Consultoria", estudo: "Estudo", operacional: "Operacional", pessoal: "Pessoal" };
const PRIORIDADES = { alta: "Alta", media: "Média", baixa: "Baixa" };
const RECORRENCIAS = { nenhuma: "Não se repete", diaria: "Diária", semanal: "Semanal", quinzenal: "Quinzenal", mensal: "Mensal", trimestral: "Trimestral", anual: "Anual" };

type Task = {
  _id: string; titulo?: string; vital?: boolean; top3?: boolean; evento?: boolean; tipoTarefa?: string | null; prioridade?: string | null;
  status?: string; statusEfetivo?: string; dataInicio?: string | null; dataPrevista?: string | null; dataFim?: string | null;
  prazo?: string | null; atrasada?: boolean; feitaEm?: string | null; minutos?: number; tempoEsperado?: number | null; horario?: string | null;
  recorrencia?: string; recorrenciaIntervalo?: number; responsavel?: string | null; projectId?: string | null; projetoTitulo?: string | null;
  notaRapida?: string | null; linkConteudo?: string | null; primeiroPasso?: string | null; bloco?: string | null; energia?: string | null;
  habitId?: string | null; identityId?: string | null; visionId?: string | null; pillarId?: string | null; materialId?: string | null;
  reuniaoId?: string | null; batalhaId?: string | null; clienteId?: string | null; consultoriaId?: string | null; temaId?: string | null;
  canalId?: string | null; tipoConteudo?: string | null; statusConteudo?: string | null; imagens?: string[]; imagensUrls?: string[];
};
type Ref = { _id: string; titulo?: string; nome?: string; tipo?: string; icone?: string; projectId?: string };
type Project = Ref;
type Options = Partial<Record<"projetos" | "identidades" | "visoes" | "pilares" | "materiais" | "reunioes" | "batalhas" | "cadastros", Ref[]>>;
type Data = { tarefas?: Task[]; habitos?: Ref[]; opcoes?: Options };

const BLOCOS = { manha: "Manhã", tarde: "Tarde", noite: "Noite", qualquer: "Qualquer horário" };
const ENERGIAS = { alta: "Alta energia", media: "Média energia", baixa: "Baixa energia" };
const TIPOS_CONTEUDO = { video: "Vídeo longo", short: "Short", reels: "Reels", post: "Post", carrossel: "Carrossel", story: "Story", live: "Live", artigo: "Artigo", podcast: "Podcast" };
const STATUS_CONTEUDO = { ideia: "Ideia", roteiro: "Roteiro", gravacao: "Gravação", edicao: "Edição", agendado: "Agendado", publicado: "Publicado" };
const refs = (list: Ref[] | undefined) => Object.fromEntries((list ?? []).map((r) => [r._id, r.titulo ?? r.nome ?? r._id]));

const brDay = (v?: string | null) => day(v).split("-").reverse().join("/");
const PRIO_ORDER: Record<string, number> = { alta: 0, media: 1, baixa: 2 };

export function TasksScreen() {
  const q = useAln<Data>("listTarefas");
  const [filter, setFilter] = useState("abertas");
  const [project, setProject] = useState("");
  const [title, setTitle] = useState("");
  const [editing, setEditing] = useState<Task | "new" | null>(null);
  const [linking, setLinking] = useState(false);
  const { busy, run } = useAction();

  const tasks = q.data?.tarefas ?? [];
  const projects = q.data?.opcoes?.projetos ?? [];
  const own = ownProject(projects);
  const target = project || own?._id;
  const isOurs = (t: Task) => (project ? t.projectId === project : isImobTask(t, own));
  const scoped = tasks.filter(isOurs);
  const filters: Record<string, [string, (t: Task) => boolean]> = {
    abertas: ["Abertas", isOpen],
    hoje: ["Hoje", (t) => isOpen(t) && (!!t.top3 || (!!dueOf(t) && dueOf(t) <= today()))],
    atrasadas: ["Atrasadas", (t) => !!t.atrasada],
    feitas: ["Feitas", (t) => !!t.feitaEm],
    todas: ["Todas", () => true],
  };
  const visible = scoped.filter(filters[filter][1]).sort((a, b) =>
    filter === "feitas"
      ? (b.feitaEm ?? "").localeCompare(a.feitaEm ?? "")
      : (dueOf(a) || "9999").localeCompare(dueOf(b) || "9999") || (PRIO_ORDER[a.prioridade ?? ""] ?? 3) - (PRIO_ORDER[b.prioridade ?? ""] ?? 3));

  const groupOf = (t: Task) =>
    t.feitaEm ? "Concluídas" : t.atrasada ? "Atrasadas" : !dueOf(t) ? "Sem prazo" : dueOf(t) <= today() ? "Hoje" : "Próximos dias";
  const groups = ["Atrasadas", "Hoje", "Próximos dias", "Sem prazo", "Concluídas"]
    .map((label) => [label, visible.filter((t) => groupOf(t) === label)] as const)
    .filter(([, list]) => list.length);

  const quickCreate = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!title.trim()) return;
    const ok = await run(async () => {
      await mutate("alinhamento:addRegistro", {
        tipo: "tarefa", titulo: title.trim(), vital: true, tipoTarefa: "operacional", statusTarefa: "a_fazer",
        ...(target ? { projectId: target } : { notaRapida: TAG }),
      });
      return true;
    }, "Tarefa criada e sincronizada com o Triforce!");
    if (ok) setTitle("");
  };

  const link = (t: Task) =>
    run(() => mutate("alinhamento:updateRegistro", {
      tipo: "tarefa", id: t._id,
      ...(target ? { projectId: target } : { notaRapida: [t.notaRapida?.trim(), TAG].filter(Boolean).join(" ") }),
    }), "Tarefa vinculada ao ImobGrowth.");

  return (
    <Page title="ImobGrowth · Tarefas" subtitle="Sincronizado com as Tarefas Vitais do Triforce"
      actions={<Btn onClick={() => setEditing("new")}>Nova tarefa</Btn>}>
      <QueryState q={q} />
      {q.data && (
        <>
          <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
            <Kpi label="Abertas" value={scoped.filter(filters.abertas[1]).length} />
            <Kpi label="Atrasadas" value={scoped.filter(filters.atrasadas[1]).length} color="#F87171" />
            <Kpi label="Para hoje" value={scoped.filter(filters.hoje[1]).length} />
            <Kpi label="Feitas" value={scoped.filter(filters.feitas[1]).length} color="#10B981" />
          </div>
          <div className="flex flex-wrap items-center justify-between gap-2">
            <Chips options={Object.fromEntries(Object.entries(filters).map(([k, [label, match]]) => [k, `${label} (${scoped.filter(match).length})`]))}
              value={filter} onChange={setFilter} />
            <div className="flex gap-2">
              <Select aria-label="Projeto" placeholder="Projeto do ImobGrowth" value={project} onChange={(e) => setProject(e.target.value)}
                options={Object.fromEntries(projects.map((p) => [p._id, p.titulo ?? p._id]))} />
              <Btn variant="ghost" onClick={() => setLinking(true)}>Vincular existente</Btn>
            </div>
          </div>
          <form className="flex gap-2" onSubmit={quickCreate}>
            <input className={inputClass} placeholder="Nova tarefa rápida…" aria-label="Nova tarefa rápida" value={title} onChange={(e) => setTitle(e.target.value)} />
            <Btn type="submit" loading={busy}>Criar</Btn>
          </form>
          {!groups.length && <Empty>Nenhuma tarefa neste filtro.</Empty>}
          {groups.map(([label, list]) => (
            <Card key={label} className="space-y-2">
              <h2 className="font-bold">{label} ({list.length})</h2>
              {list.map((t) => (
                <div key={t._id} className="flex items-center gap-3 border-t border-border pt-2">
                  <input type="checkbox" className="size-4" aria-label={`Concluir ${t.titulo}`} checked={!!t.feitaEm}
                    disabled={busy || statusOf(t) === "cancelado"}
                    onChange={(e) => void run(() => mutate("alinhamento:marcarHoje", { taskId: t._id, feito: e.target.checked }),
                      e.target.checked ? "Tarefa concluída." : "Tarefa reaberta.")} />
                  <button type="button" className="min-w-0 flex-1 cursor-pointer text-left" onClick={() => setEditing(t)}>
                    <div className={cn("text-sm font-semibold", t.feitaEm && "text-muted-foreground line-through")}>{t.titulo}</div>
                    <div className="text-xs text-muted-foreground">
                      {[dueOf(t) && brDay(dueOf(t)), t.horario, t.projetoTitulo, t.responsavel].filter(Boolean).join(" · ")}
                    </div>
                  </button>
                  {t.top3 && <Pill color="#F5B942">Top 3</Pill>}
                  {t.prioridade && <Pill>{PRIORIDADES[t.prioridade as keyof typeof PRIORIDADES]}</Pill>}
                </div>
              ))}
            </Card>
          ))}
        </>
      )}
      <Modal open={linking} onClose={() => setLinking(false)} title="Vincular tarefa do Triforce ao ImobGrowth" wide>
        <div className="space-y-2">
          {!tasks.some((t) => isOpen(t) && !isOurs(t)) && <Empty>Não há tarefa aberta fora do ImobGrowth.</Empty>}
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

function TaskModal({ task, data: all, target, onClose }: { task: Task | null; data?: Data; target?: string; onClose: () => void }) {
  const opcoes = all?.opcoes ?? {};
  const projects = opcoes.projetos ?? [];
  const cadastros = (tipo: string) => refs(opcoes.cadastros?.filter((c) => c.tipo === tipo));
  const [images, setImages] = useState(() => (task?.imagens ?? []).map((id, i) => ({ id, url: task?.imagensUrls?.[i] ?? "" })));
  const [uploading, setUploading] = useState(false);
  const addImages = async (files: File[]) => {
    const list = files.filter((f) => f.type.startsWith("image/"));
    if (!list.length) return;
    if (images.length + list.length > 20) return void toast.error("Máximo de 20 imagens por tarefa.");
    setUploading(true);
    try {
      for (const file of list) {
        const url = await uploadImage(file);
        setImages((old) => [...old, { id: url.split("/").pop() ?? url, url }]);
      }
    } catch (error) {
      toast.error((error as Error).message);
    }
    setUploading(false);
  };
  const [f, setF] = useState({
    titulo: task?.titulo ?? "", status: task ? statusOf(task) : "a_fazer", tipoTarefa: task?.tipoTarefa ?? "tarefa",
    prioridade: task?.prioridade ?? "", dataInicio: day(task?.dataInicio), dataPrevista: day(task?.dataPrevista), dataFim: day(task?.dataFim),
    horario: task?.horario ?? "", tempoEsperado: String(task?.tempoEsperado ?? ""), minutos: task?.minutos ? String(task.minutos) : "",
    recorrencia: task?.recorrencia ?? "nenhuma", recorrenciaIntervalo: String(task?.recorrenciaIntervalo ?? 1),
    responsavel: task?.responsavel ?? "", projectId: task ? (task.projectId ?? "") : (target ?? ""),
    primeiroPasso: task?.primeiroPasso ?? "", notaRapida: task?.notaRapida ?? (target ? "" : TAG), linkConteudo: task?.linkConteudo ?? "",
    bloco: task?.bloco ?? "", energia: task?.energia ?? "", habitId: task?.habitId ?? "", identityId: task?.identityId ?? "",
    visionId: task?.visionId ?? "", pillarId: task?.pillarId ?? "", materialId: task?.materialId ?? "", reuniaoId: task?.reuniaoId ?? "",
    batalhaId: task?.batalhaId ?? "", clienteId: task?.clienteId ?? "", consultoriaId: task?.consultoriaId ?? "",
    temaId: task?.temaId ?? "", canalId: task?.canalId ?? "", tipoConteudo: task?.tipoConteudo ?? "", statusConteudo: task?.statusConteudo ?? "",
  });
  const [flags, setFlags] = useState({ vital: task?.vital ?? true, top3: !!task?.top3, evento: !!task?.evento });
  const { busy, run } = useAction();

  // Só os campos editados aqui vão no envio; o servidor preserva os demais.
  const save = async (e: React.FormEvent) => {
    e.preventDefault();
    let link = f.linkConteudo.trim();
    if (link && !/^https?:\/\//i.test(link)) link = `https://${link}`;
    const data = {
      ...f, ...flags, tipo: "tarefa", titulo: f.titulo.trim(), prioridade: f.prioridade || null,
      dataInicio: f.dataInicio || null, dataPrevista: f.dataPrevista || null, dataFim: f.dataFim || null,
      tempoEsperado: parseInt(f.tempoEsperado) || null, minutos: parseInt(f.minutos) || 0,
      recorrenciaIntervalo: f.recorrencia === "nenhuma" ? null : parseInt(f.recorrenciaIntervalo) || 1,
      projectId: f.projectId || null, linkConteudo: link, imagens: images.map((i) => i.id),
      // Lista vazia no select = sem vínculo.
      ...Object.fromEntries((["bloco", "energia", "habitId", "identityId", "visionId", "pillarId", "materialId", "reuniaoId", "batalhaId",
        "clienteId", "consultoriaId", "temaId", "canalId", "tipoConteudo", "statusConteudo"] as const).map((k) => [k, f[k] || null])),
    };
    const ok = await run(async () => {
      await (task ? mutate("alinhamento:updateRegistro", { ...data, id: task._id }) : mutate("alinhamento:addRegistro", data));
      return true;
    }, "Tarefa salva.");
    if (ok) onClose();
  };

  const remove = async () => {
    if (!task || !window.confirm("Excluir tarefa?")) return;
    const ok = await run(async () => (await mutate("alinhamento:removeRegistro", { tipo: "tarefa", id: task._id }), true), "Tarefa excluída.");
    if (ok) onClose();
  };

  const input = (label: string, k: keyof typeof f, type = "text") => (
    <Field label={label}>
      <input className={inputClass} type={type} required={k === "titulo"} value={f[k]} onChange={(e) => setF({ ...f, [k]: e.target.value })} />
    </Field>
  );
  const select = (label: string, k: keyof typeof f, options: Record<string, string>, placeholder?: string) => (
    <Field label={label}>
      <Select options={options} placeholder={placeholder} value={f[k]} onChange={(e) => setF({ ...f, [k]: e.target.value })} />
    </Field>
  );

  return (
    <Modal open onClose={onClose} title={task ? "Editar tarefa" : "Nova tarefa"} wide>
      <form className="space-y-3" onSubmit={save} onPaste={(e) => void addImages([...e.clipboardData.files])}>
        {input("Nome da tarefa", "titulo")}
        <div className="flex flex-wrap gap-4 text-sm">
          {(["vital", "top3", "evento"] as const).map((k) => (
            <label key={k} className="flex cursor-pointer items-center gap-2">
              <input type="checkbox" className="size-4" checked={flags[k]} onChange={(e) => setFlags({ ...flags, [k]: e.target.checked })} />
              {{ vital: "Vital", top3: "Top 3", evento: "Evento" }[k]}
            </label>
          ))}
        </div>
        <div className="grid gap-3 sm:grid-cols-3">
          {select("Status", "status", STATUS)}
          {select("Tipo", "tipoTarefa", TIPOS)}
          {select("Prioridade", "prioridade", PRIORIDADES, "Sem prioridade")}
          {input("Início", "dataInicio", "date")}
          {input("Prazo", "dataPrevista", "date")}
          {input("Fim", "dataFim", "date")}
          {input("Horário", "horario", "time")}
          {input("Tempo esperado (min)", "tempoEsperado", "number")}
          {input("Tempo gasto (min)", "minutos", "number")}
          {select("Repetição", "recorrencia", RECORRENCIAS)}
          {f.recorrencia !== "nenhuma" && input("A cada", "recorrenciaIntervalo", "number")}
          {input("Responsável", "responsavel")}
        </div>
        {select("Projeto", "projectId", refs(projects), "Sem projeto")}
        {opcoes.batalhas?.some((b) => b.projectId === f.projectId) && select("Batalha vital", "batalhaId", refs(opcoes.batalhas.filter((b) => b.projectId === f.projectId)), "Nenhuma")}
        <div className="grid gap-3 sm:grid-cols-2">
          {select("Bloco de tempo", "bloco", BLOCOS, "Nenhum")}
          {select("Energia que exige", "energia", ENERGIAS, "Não definida")}
        </div>
        <details>
          <summary className="cursor-pointer text-sm font-semibold">Conexões</summary>
          <div className="mt-2 grid gap-3 sm:grid-cols-2">
            {select("Hábito", "habitId", refs(all?.habitos), "Nenhum")}
            {select("Avatar (ID Pessoal)", "identityId", refs(opcoes.identidades), "Nenhum")}
            {select("Visão / Grande sonho", "visionId", refs(opcoes.visoes), "Nenhuma")}
            {select("Pilar", "pillarId", refs(opcoes.pilares), "Nenhum")}
            {select("Livro / Curso", "materialId", refs(opcoes.materiais), "Nenhum")}
            {select("Reunião / Sprint", "reuniaoId", refs(opcoes.reunioes), "Nenhuma")}
            {select("Cliente", "clienteId", cadastros("cliente"), "Nenhum")}
            {select("Consultoria", "consultoriaId", cadastros("consultoria"), "Nenhuma")}
          </div>
        </details>
        {(f.tipoTarefa === "conteudo" || f.tipoConteudo) && (
          <div className="grid gap-3 sm:grid-cols-2">
            {select("Formato do conteúdo", "tipoConteudo", TIPOS_CONTEUDO, "Não definido")}
            {select("Status do conteúdo", "statusConteudo", STATUS_CONTEUDO, "Não definido")}
            {select("Canal", "canalId", cadastros("canal"), "Nenhum")}
            {select("Tema do conteúdo", "temaId", cadastros("tema"), "Nenhum")}
          </div>
        )}
        <div className="flex flex-wrap items-center gap-2">
          {images.map((img) => (
            <div key={img.id} className="relative">
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <a href={img.url} target="_blank" rel="noreferrer"><img src={img.url} alt="" className="size-20 rounded-lg object-cover" /></a>
              <button type="button" aria-label="Remover imagem" onClick={() => setImages(images.filter((i) => i !== img))}
                className="absolute right-0 top-0 cursor-pointer rounded-full bg-black/70 px-1.5 text-xs text-white">×</button>
            </div>
          ))}
          <label className="cursor-pointer rounded-lg border border-border px-3.5 py-2 text-sm font-semibold hover:bg-muted">
            {uploading ? "Enviando…" : "Adicionar imagem (ou Ctrl+V)"}
            <input type="file" accept="image/*" multiple className="sr-only" disabled={uploading}
              onChange={(e) => { const files = [...(e.target.files ?? [])]; e.target.value = ""; void addImages(files); }} />
          </label>
        </div>
        {input("Primeiro passo", "primeiroPasso")}
        <Field label="Nota"><textarea className={inputClass} rows={3} value={f.notaRapida} onChange={(e) => setF({ ...f, notaRapida: e.target.value })} /></Field>
        {input("Link", "linkConteudo")}
        <div className="flex justify-between">
          <Btn type="submit" loading={busy} disabled={uploading}>Salvar</Btn>
          {task && <Btn type="button" variant="danger" disabled={busy} onClick={() => void remove()}>Excluir</Btn>}
        </div>
      </form>
    </Modal>
  );
}
