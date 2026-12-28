"use client";

// Formulário completo da tarefa e os tipos compartilhados pela tela de Tarefas.
import { CalendarClock, Diamond, Star } from "lucide-react";
import { useState } from "react";
import { toast } from "sonner";
import { mutate, uploadImage } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { INFRA_OPTIONS, TAG, day, noteInfras, projectInfra, setNoteInfras, statusOf, today } from "@/lib/gestao/tasks";
import { Dialog, DialogContent, DialogTitle } from "@/components/ui/dialog";
import { cn } from "@/lib/utils";
import { Btn, Field, Select, inputClass } from "@/components/imobgrowth/app/ui";
import { SaasChips } from "../costs/SaasChips";
import { Choice, Clarity, Label, Toggle } from "./TaskFields";
import { addDays } from "./dates";

const STATUS = { a_fazer: "A fazer", em_andamento: "Em andamento", aguardando: "Aguardando", feito: "Feito", cancelado: "Cancelado" };
const TIPOS = { tarefa: "Tarefa", conteudo: "Conteúdo", reuniao: "Reunião", sprint: "Sprint", consultoria: "Consultoria", estudo: "Estudo", operacional: "Operacional", pessoal: "Pessoal" };
export const PRIORIDADES = { alta: "Alta", media: "Média", baixa: "Baixa" };
const RECORRENCIAS = { nenhuma: "Não se repete", diaria: "Diária", semanal: "Semanal", quinzenal: "Quinzenal", mensal: "Mensal", trimestral: "Trimestral", anual: "Anual" };
export const BLOCOS = { manha: "Manhã", tarde: "Tarde", noite: "Noite", qualquer: "Qualquer horário" };
export const ENERGIAS = { alta: "Alta energia", media: "Média energia", baixa: "Baixa energia" };
const TEMPOS = { "15": "15", "30": "30", "60": "60", "120": "120" };
const BLOCOS_CURTOS = { manha: "Manhã", tarde: "Tarde", noite: "Noite", qualquer: "Qualquer" };
const ENERGIAS_CURTAS = { alta: "Alta", media: "Média", baixa: "Baixa" };
const LEVEL_COLORS = { alta: "#F87171", media: "#F5B942", baixa: "#38BDF8" };
const TIPOS_CONTEUDO = { video: "Vídeo longo", short: "Short", reels: "Reels", post: "Post", carrossel: "Carrossel", story: "Story", live: "Live", artigo: "Artigo", podcast: "Podcast" };
const STATUS_CONTEUDO = { ideia: "Ideia", roteiro: "Roteiro", gravacao: "Gravação", edicao: "Edição", agendado: "Agendado", publicado: "Publicado" };

export type Task = {
  _id: string; titulo?: string; vital?: boolean; top3?: boolean; evento?: boolean; tipoTarefa?: string | null; prioridade?: string | null;
  status?: string; statusEfetivo?: string; dataInicio?: string | null; dataPrevista?: string | null; dataFim?: string | null;
  prazo?: string | null; atrasada?: boolean; feitaEm?: string | null; minutos?: number; tempoEsperado?: number | null; horario?: string | null;
  recorrencia?: string; recorrenciaIntervalo?: number; responsavel?: string | null; projectId?: string | null; projetoTitulo?: string | null;
  notaRapida?: string | null; linkConteudo?: string | null; primeiroPasso?: string | null; bloco?: string | null; energia?: string | null;
  habitId?: string | null; identityId?: string | null; visionId?: string | null; pillarId?: string | null; materialId?: string | null;
  reuniaoId?: string | null; batalhaId?: string | null; clienteId?: string | null; consultoriaId?: string | null; temaId?: string | null;
  canalId?: string | null; tipoConteudo?: string | null; statusConteudo?: string | null; imagens?: string[]; imagensUrls?: string[];
  xpGanho?: number;
};
type Ref = { _id: string; titulo?: string; nome?: string; tipo?: string; icone?: string; projectId?: string };
type Options = Partial<Record<"projetos" | "identidades" | "visoes" | "pilares" | "materiais" | "reunioes" | "batalhas" | "cadastros", Ref[]>>;
export type Data = { tarefas?: Task[]; habitos?: Ref[]; opcoes?: Options };

const refs = (list: Ref[] | undefined) => Object.fromEntries((list ?? []).map((r) => [r._id, r.titulo ?? r.nome ?? r._id]));

export function TaskModal({ task, data: all, target, onClose }: { task: Task | null; data?: Data; target?: string; onClose: () => void }) {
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
  // Começa aberto quando a tarefa já usa algum campo escondido.
  const [hasDetails] = useState(() => !!(task?.dataInicio || task?.dataFim || task?.horario || task?.minutos || task?.responsavel
    || (task?.recorrencia && task.recorrencia !== "nenhuma")));
  const set = (k: keyof typeof f) => (value: string) => setF((old) => ({ ...old, [k]: value }));
  const isContent = f.tipoTarefa === "conteudo" || !!f.tipoConteudo;

  // A infra do projeto vem travada; as demais são hashtags na nota.
  const fromProject = projectInfra(projects.find((p) => p._id === f.projectId)?.titulo ?? "");
  const tagged = noteInfras(f.notaRapida);
  const infras = fromProject && !tagged.includes(fromProject) ? [fromProject, ...tagged] : tagged;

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

  const quickDates: [string, string][] = [["Hoje", today()], ["Amanhã", addDays(today(), 1)], ["+7 dias", addDays(today(), 7)]];

  return (
    <Dialog open onOpenChange={(v) => !v && onClose()}>
      <DialogContent className="flex max-h-[92vh] flex-col gap-0 overflow-hidden p-0 sm:max-w-4xl" aria-describedby={undefined}>
        <form className="flex min-h-0 flex-col" onSubmit={save} onPaste={(e) => void addImages([...e.clipboardData.files])}
          onKeyDown={(e) => {
            if (e.key === "Enter" && (e.ctrlKey || e.metaKey) && !busy && !uploading) {
              e.preventDefault();
              e.currentTarget.requestSubmit();
            }
          }}>
          <header className={cn("flex flex-wrap items-center gap-3 border-b border-border bg-gradient-to-r to-transparent py-3 pl-5 pr-12",
            flags.top3 ? "from-[#F5B942]/20" : "from-primary/15")}>
            <DialogTitle className="mr-auto">{task ? "Editar tarefa" : "Nova tarefa"}</DialogTitle>
            <Toggle icon={Star} label="Vital 3" color="#F5B942" on={flags.top3} onChange={(top3) => setFlags({ ...flags, top3 })} />
            <Toggle icon={Diamond} label="Vital" color="#38BDF8" on={flags.vital} onChange={(vital) => setFlags({ ...flags, vital })} />
            <Toggle icon={CalendarClock} label="Evento" color="#A78BFA" on={flags.evento} onChange={(evento) => setFlags({ ...flags, evento })} />
          </header>

          <div className="grid min-h-0 gap-x-6 gap-y-4 overflow-y-auto p-5 md:grid-cols-[1fr_20rem] md:grid-rows-[auto_1fr]">
            <div className="space-y-3">
              <input className="w-full border-b-2 border-border bg-transparent pb-2 text-xl font-bold outline-none placeholder:text-muted-foreground focus:border-primary"
                required autoFocus={!task} placeholder="O que precisa ser feito?" aria-label="Nome da tarefa" value={f.titulo}
                onChange={(e) => set("titulo")(e.target.value)} />
              <div className="rounded-xl border border-primary/40 bg-primary/5 p-3">
                <Label>→ Primeiro passo</Label>
                <input className={inputClass} placeholder="A menor ação que destrava a tarefa" aria-label="Primeiro passo" value={f.primeiroPasso}
                  onChange={(e) => set("primeiroPasso")(e.target.value)} />
              </div>
            </div>

            <div className="space-y-4 md:col-start-2 md:row-span-2 md:row-start-1 md:border-l md:border-border md:pl-6">
              <div role="group" aria-label="Quando">
                <Label>Quando</Label>
                <div className="mb-1.5 flex gap-1.5">
                  {quickDates.map(([label, date]) => (
                    <button key={label} type="button" aria-pressed={f.dataPrevista === date}
                      onClick={() => set("dataPrevista")(f.dataPrevista === date ? "" : date)}
                      className={cn("flex-1 cursor-pointer rounded-lg border px-2.5 py-1.5 text-xs font-semibold transition",
                        f.dataPrevista === date ? "border-primary bg-primary/20" : "border-border text-muted-foreground hover:bg-muted")}>
                      {label}
                    </button>
                  ))}
                </div>
                <input className={inputClass} type="date" aria-label="Prazo" value={f.dataPrevista} onChange={(e) => set("dataPrevista")(e.target.value)} />
              </div>
              <Choice label="Prioridade" options={PRIORIDADES} colors={LEVEL_COLORS} value={f.prioridade} onChange={set("prioridade")} />
              <Choice label="Tempo (min)" options={TEMPOS} value={f.tempoEsperado} onChange={set("tempoEsperado")}>
                <input className={cn(inputClass, "mt-1.5")} type="number" min={0} placeholder="Outro valor" aria-label="Tempo esperado em minutos"
                  value={f.tempoEsperado} onChange={(e) => set("tempoEsperado")(e.target.value)} />
              </Choice>
              <Choice label="Energia" options={ENERGIAS_CURTAS} colors={LEVEL_COLORS} value={f.energia} onChange={set("energia")} />
              <Choice label="Bloco do dia" options={BLOCOS_CURTOS} value={f.bloco} onChange={set("bloco")} />
              {select("Status", "status", STATUS)}
              <div role="group" aria-label="Infras">
                <Label>Infras</Label>
                <SaasChips options={INFRA_OPTIONS} value={infras} locked={fromProject}
                  onChange={(next) => set("notaRapida")(setNoteInfras(f.notaRapida, infras, next))} />
              </div>
              {select("Projeto", "projectId", refs(projects), "Sem projeto")}
              {opcoes.batalhas?.some((b) => b.projectId === f.projectId) && select("Batalha vital", "batalhaId", refs(opcoes.batalhas.filter((b) => b.projectId === f.projectId)), "Nenhuma")}
            </div>

            <div className="space-y-3">
              <Field label="Nota"><textarea className={inputClass} rows={3} value={f.notaRapida} onChange={(e) => set("notaRapida")(e.target.value)} /></Field>
              {input("Link", "linkConteudo")}
              <div className="flex flex-wrap items-center gap-2">
                {images.map((img) => (
                  <div key={img.id} className="relative">
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <a href={img.url} target="_blank" rel="noreferrer"><img src={img.url} alt="" className="size-20 rounded-lg object-cover" /></a>
                    <button type="button" aria-label="Remover imagem" onClick={() => setImages(images.filter((i) => i !== img))}
                      className="absolute right-0 top-0 cursor-pointer rounded-full bg-black/70 px-1.5 text-xs text-white">×</button>
                  </div>
                ))}
                <label className="cursor-pointer rounded-lg border border-dashed border-border px-3.5 py-2 text-xs font-semibold text-muted-foreground hover:bg-muted">
                  {uploading ? "Enviando…" : "+ Imagem (ou Ctrl+V)"}
                  <input type="file" accept="image/*" multiple className="sr-only" disabled={uploading}
                    onChange={(e) => { const files = [...(e.target.files ?? [])]; e.target.value = ""; void addImages(files); }} />
                </label>
              </div>
              <details className="rounded-xl border border-border p-3" open={hasDetails || isContent}>
                <summary className="cursor-pointer text-sm font-semibold">Mais detalhes</summary>
                <div className="mt-3 grid gap-3 sm:grid-cols-2">
                  {select("Tipo", "tipoTarefa", TIPOS)}
                  {input("Responsável", "responsavel")}
                  {input("Início", "dataInicio", "date")}
                  {input("Fim", "dataFim", "date")}
                  {input("Horário", "horario", "time")}
                  {input("Tempo gasto (min)", "minutos", "number")}
                  {select("Repetição", "recorrencia", RECORRENCIAS)}
                  {f.recorrencia !== "nenhuma" && input("A cada", "recorrenciaIntervalo", "number")}
                  {isContent && (
                    <>
                      {select("Formato do conteúdo", "tipoConteudo", TIPOS_CONTEUDO, "Não definido")}
                      {select("Status do conteúdo", "statusConteudo", STATUS_CONTEUDO, "Não definido")}
                      {select("Canal", "canalId", cadastros("canal"), "Nenhum")}
                      {select("Tema do conteúdo", "temaId", cadastros("tema"), "Nenhum")}
                    </>
                  )}
                </div>
              </details>
              <details className="rounded-xl border border-border p-3">
                <summary className="cursor-pointer text-sm font-semibold">Conexões</summary>
                <div className="mt-3 grid gap-3 sm:grid-cols-2">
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
            </div>
          </div>

          <footer className="flex flex-wrap items-center gap-3 border-t border-border px-5 py-3">
            {task && <Btn type="button" variant="danger" disabled={busy} onClick={() => void remove()}>Excluir</Btn>}
            <Clarity checks={[
              ["primeiro passo", !!f.primeiroPasso.trim()],
              ["prazo", !!(f.dataPrevista || f.dataFim || f.dataInicio)],
              ["prioridade", !!f.prioridade],
              ["tempo", !!parseInt(f.tempoEsperado)],
            ]} />
            <span className="ml-auto hidden text-[11px] text-muted-foreground sm:block">Ctrl+Enter</span>
            <Btn type="submit" className="ml-auto px-8 sm:ml-0" loading={busy} disabled={uploading}>Salvar</Btn>
          </footer>
        </form>
      </DialogContent>
    </Dialog>
  );
}
