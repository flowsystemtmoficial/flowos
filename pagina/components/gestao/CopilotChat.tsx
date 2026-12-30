"use client";

// Conversa com a Imob IA: a mesma do mentor no app antigo, filtrada pelo papel da infra.
// Aberta pelo botão flutuante (CopilotFab).
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { ArrowUp, Brain, Globe, Loader2, Maximize2, Minimize2, MoreHorizontal, Paperclip, Plus, Radar as RadarIcon, Trash2, X } from "lucide-react";
import { useEffect, useRef, useState } from "react";
import { toast } from "sonner";
import { mentorStream, mutate, query } from "@/lib/imob-app/api";
import { useWorkspace } from "@/lib/gestao/business";
import { IMOB_AI_PROMPT } from "@/lib/gestao/copilot-prompt";
import { featureSheets } from "@/lib/gestao/features-context";
import { list, str, type Obj } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { QueryState, inputClass } from "@/components/imobgrowth/app/ui";
import { CostWizard } from "./copilot/CostWizard";
import { PurchaseWizard } from "./copilot/PurchaseWizard";
import { AiMessage, Markdown, Orb, UserMessage } from "./copilot/Message";
import { Radar } from "./copilot/Radar";
import { P } from "@/lib/gestao/product";

export const AI_NAME = `${P.aiName}`;
const ROLE = `Infraestrutura de IA · ${P.sectorBr}`;
const ACCEPT = ".png,.jpg,.jpeg,.webp,.pdf,.mp3,.wav,.m4a,.ogg";
const MIME: Record<string, string> = {
  png: "image/png", jpg: "image/jpeg", jpeg: "image/jpeg", webp: "image/webp", pdf: "application/pdf",
  mp3: "audio/mpeg", wav: "audio/wav", m4a: "audio/mp4", ogg: "audio/ogg",
};
const MB = 1024 * 1024;
// Pedido curto para cadastrar um custo abre o cartão. Com número ou pergunta, a IA trata: o cartão começaria vazio.
const COST_INTENT = /^(?!.*[\d?]).{0,200}\b(cadastr\w*|nov[oa]|adicion\w*|lan[cç]\w*|registr\w*|inclu\w*)\b.{0,30}\bcustos?\b/i;

type Attachment = { name: string; mimeType: string; data: string; size: number };

/** Só os turnos deste assistente (a conversa é dividida com os outros papéis do mentor). */
function mine(messages: Obj[]) {
  let role = "supremo";
  return messages.filter((m) => {
    if (m.role === "user") {
      const body = str(m.body);
      role = /^\[PAPEL ATIVO:\s*([^([\]\n]+)/.exec(body)?.[1].trim().toLowerCase() ?? "supremo";
      // A IA já se chamou "Jarvis · <infra>": o setor liga as conversas antigas.
      if (role.startsWith("jarvis · ") && body.split("\n")[0].toLowerCase().includes(`(${ROLE.toLowerCase()})]`)) role = AI_NAME.toLowerCase();
    }
    return role === AI_NAME.toLowerCase();
  });
}

const shown = (body: string) => /^\[PAPEL ATIVO:[^\]]+\][\s\S]*?\n\nSOLICITAÇÃO:\n([\s\S]*)$/.exec(body)?.[1] ?? body;

const base64 = (file: File) =>
  new Promise<string>((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result).split(",")[1] ?? "");
    reader.onerror = () => reject(new Error("Não deu para ler o arquivo."));
    reader.readAsDataURL(file);
  });

const iconBtn = "cursor-pointer rounded-lg p-1.5 text-muted-foreground hover:bg-muted hover:text-foreground disabled:cursor-default disabled:opacity-40";

type Props = {
  /** Tela aberta ("Grupo › Item") e sua rota, para a IA saber do que se trata o pedido. */
  screen: string;
  path: string;
  /** Texto vindo da busca. */
  draft?: { id: number; text: string };
  expanded: boolean;
  onExpand: () => void;
  onClose: () => void;
};

export function CopilotChat({ screen, path, draft, expanded, onExpand, onClose }: Props) {
  const client = useQueryClient();
  const market = useWorkspace().data?.market;
  const [text, setText] = useState(draft?.text ?? "");
  const [seen, setSeen] = useState(draft?.id);
  if (draft && draft.id !== seen) {
    setSeen(draft.id);
    setText(draft.text);
  }
  const input = useRef<HTMLTextAreaElement>(null);
  useEffect(() => {
    if (!draft) return;
    // Espera o modal da busca fechar; antes disso ele segura o foco.
    const timer = window.setTimeout(() => input.current?.focus(), 250);
    return () => window.clearTimeout(timer);
  }, [draft]);
  const [sending, setSending] = useState("");
  const [live, setLive] = useState("");
  const [files, setFiles] = useState<Attachment[]>([]);
  const [topic, setTopic] = useState("");
  const [web, setWeb] = useState(false);
  const [deep, setDeep] = useState(false);
  const [home, setHome] = useState(false);
  const [menu, setMenu] = useState(false);
  // Muda a cada abertura: um pedido novo recomeça o cartão do zero.
  const [wizard, setWizard] = useState(0);
  const [wizardOpen, setWizardOpen] = useState<"" | "custo" | "compra">("");
  const status = useQuery({
    queryKey: ["imobAiStatus"],
    queryFn: () => query<{ enabled?: boolean; researchEnabled?: boolean; research_daily?: number; researchDailyLimit?: number }>("ai:triforceMentorStatus"),
  });
  const chat = useQuery({
    queryKey: ["imobAiChat"],
    queryFn: async () => {
      const sessions = await query<Obj[]>("ai:triforceMentorSessions");
      if (!sessions.length) return { sessionId: "", messages: [] as Obj[] };
      const result = await query<Obj>("ai:triforceMentorMessages", { sessionId: sessions[0].id });
      return { sessionId: str(result.sessionId) || str(sessions[0].id), messages: list(result.messages) };
    },
  });
  const enabled = status.data?.enabled === true;
  const canSearch = status.data?.researchEnabled !== false;
  const messages = mine(chat.data?.messages ?? []);
  const showRadar = !!chat.data && !sending && (home || (!messages.length && !wizardOpen));

  // Acompanha a resposta, a menos que o usuário tenha subido para reler.
  const scroller = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const box = scroller.current;
    if (box && !showRadar) box.scrollTop = box.scrollHeight;
  }, [messages.length, sending, wizard, wizardOpen, showRadar]);
  useEffect(() => {
    const box = scroller.current;
    if (box && box.scrollHeight - box.scrollTop - box.clientHeight < 160) box.scrollTop = box.scrollHeight;
  }, [live]);

  // Atalho de cadastro da tela aberta.
  const create = path === "/gestao/financeiro" ? "custo" : path === "/gestao/financeiro/investimentos" ? "compra" : "";
  const createLabel = create === "compra" ? "Nova compra" : "Novo custo";

  const openWizard = (kind: "custo" | "compra") => {
    setHome(false);
    setWizard((n) => n + 1);
    setWizardOpen(kind);
  };

  const attach = async (file: File | undefined) => {
    if (!file) return;
    const mimeType = MIME[file.name.split(".").pop()?.toLowerCase() ?? ""];
    if (!mimeType) return void toast.error("Use imagem, PDF ou áudio.");
    if (file.size > 4 * MB) return void toast.error("Arquivo muito grande (máximo 4 MB).");
    // O servidor aceita até 10 MB por pedido, e o base64 aumenta os arquivos em um terço.
    if (files.reduce((sum, f) => sum + f.size, file.size) > 7 * MB) return void toast.error("Os anexos juntos passam de 7 MB.");
    try {
      const data = await base64(file);
      setFiles((all) => (all.length >= 3 ? all : [...all, { name: file.name, mimeType, data, size: file.size }]));
    } catch (e) {
      toast.error((e as Error).message);
    }
  };

  const ask = async (value: string) => {
    const question = value.trim();
    if (!question || sending) return;
    if (!files.length && !web && COST_INTENT.test(question)) {
      setText("");
      return openWizard("custo");
    }
    if (!enabled || !chat.data) return;
    if (question.length > 3000) return void toast.error("A pergunta tem mais de 3.000 caracteres.");
    if (web && !topic.trim()) return void toast.error("Informe um tema público para pesquisar.");
    const sent = files;
    setSending(sent.length ? `${question}\n📎 ${sent.map((f) => f.name).join(", ")}` : question);
    setHome(false);
    setWizardOpen("");
    setText("");
    setFiles([]);
    try {
      const sessionId = chat.data.sessionId || str((await mutate<Obj>("ai:triforceMentorCreate", { title: `[${AI_NAME}] ${question}`, focus: "business" })).id);
      const where = screen ? `\nTELA ABERTA PELO USUÁRIO AGORA: ${screen}. Se o pedido não disser do que se trata, é sobre essa tela.` : "";
      // Os catálogos só existem aqui no front: vão junto da pergunta. Só o ChefGrowth tem.
      const features = P.id === "chefgrowth" && market ? featureSheets(market) : [];
      await mentorStream({
        sessionId, requestId: crypto.randomUUID(), focus: "business", infraKey: P.key, deepMode: deep,
        question: `[PAPEL ATIVO: ${AI_NAME} (${ROLE})]\n${IMOB_AI_PROMPT}${where}\n\nSOLICITAÇÃO:\n${question}`,
        ...(features.length ? { features } : {}),
        ...(web ? { researchTopic: topic.trim() } : {}),
        ...(sent.length ? { attachments: sent.map(({ name, mimeType, data }) => ({ name, mimeType, data })) } : {}),
      }, setLive);
    } catch (e) {
      toast.error((e as Error).message);
      setText(question);
      setFiles(sent);
    }
    // A IA pode ter gravado dados: atualiza tudo.
    await client.invalidateQueries();
    setSending("");
    setLive("");
  };

  const clear = async () => {
    setMenu(false);
    if (!window.confirm(`Apagar a conversa inteira? Somem as mensagens de TODOS os papéis do mentor, não só da ${P.aiName}. Os dados da infraestrutura continuam.`)) return;
    try {
      await mutate("ai:triforceMentorDelete", { sessionId: chat.data?.sessionId || "supremo" });
    } catch (e) {
      toast.error((e as Error).message);
    }
    await client.invalidateQueries({ queryKey: ["imobAiChat"] });
  };

  const tool = (on: boolean) => cn(iconBtn, "flex items-center gap-1 text-xs", on && "bg-primary/15 font-semibold text-primary");

  return (
    <>
      <header className="flex items-center gap-2 border-b border-border bg-gradient-to-r from-primary/15 to-transparent px-3 py-2">
        <Orb busy={!!sending} />
        <div className="min-w-0 flex-1">
          <p className="text-sm leading-tight font-bold">{AI_NAME}</p>
          <p className="truncate text-xs text-muted-foreground">{sending ? "Analisando…" : screen ? `Vendo: ${screen}` : "Copiloto da operação"}</p>
        </div>
        {!!messages.length && (
          <button type="button" aria-label="Radar" title="Radar" aria-pressed={showRadar} className={cn(iconBtn, showRadar && "bg-primary/15 text-primary")} onClick={() => setHome(!home)}>
            <RadarIcon className="size-4" />
          </button>
        )}
        {!!messages.length && (
          <div className="relative">
            <button type="button" aria-label="Mais opções" aria-expanded={menu} className={iconBtn} onClick={() => setMenu(!menu)}>
              <MoreHorizontal className="size-4" />
            </button>
            {menu && (
              <button type="button" disabled={!!sending} onClick={() => void clear()}
                className="absolute top-full right-0 z-10 mt-1 flex cursor-pointer items-center gap-2 rounded-lg border border-border bg-card px-3 py-2 text-xs whitespace-nowrap shadow-lg hover:bg-muted">
                <Trash2 className="size-3.5" />Limpar conversa
              </button>
            )}
          </div>
        )}
        <button type="button" aria-label={expanded ? "Reduzir" : "Expandir"} title={expanded ? "Reduzir" : "Expandir"} className={cn(iconBtn, "hidden sm:block")} onClick={onExpand}>
          {expanded ? <Minimize2 className="size-4" /> : <Maximize2 className="size-4" />}
        </button>
        <button type="button" aria-label="Fechar" className={iconBtn} onClick={onClose}>
          <X className="size-4" />
        </button>
      </header>

      <div ref={scroller} className="no-scrollbar flex-1 overflow-x-hidden overflow-y-auto p-3">
        <div className="grid grid-cols-1 gap-4">
          <QueryState q={status} />
          <QueryState q={chat} />
          {status.data && !enabled && <p className="text-sm text-muted-foreground">A IA não está habilitada para esta conta.</p>}
          {showRadar && <Radar path={path} screen={screen} disabled={!enabled} onAsk={(q) => void ask(q)} create={create ? { label: createLabel, open: () => openWizard(create) } : undefined} />}
          {!showRadar && messages.map((m, i) => (
            m.role === "user"
              ? <UserMessage key={str(m.id) || i} text={shown(str(m.body))} />
              : <AiMessage key={str(m.id) || i} message={m} onSuggestion={i === messages.length - 1 && !sending && !wizardOpen ? (p) => void ask(p) : undefined} />
          ))}
          {sending && (
            <>
              <UserMessage text={sending} />
              <div className="flex gap-2">
                <Orb busy className="mt-0.5 size-6" />
                <div className="min-w-0 flex-1">
                  {live ? <Markdown text={live} /> : <p className="animate-pulse text-sm text-muted-foreground motion-reduce:animate-none">Cruzando os dados da infra…</p>}
                </div>
              </div>
            </>
          )}
          {/* Fica montado fora da vista para o cadastro não se perder ao olhar o radar. */}
          {wizardOpen && <div hidden={showRadar}>{wizardOpen === "compra"
            ? <PurchaseWizard key={wizard} onClose={() => setWizardOpen("")} />
            : <CostWizard key={wizard} onClose={() => setWizardOpen("")} />}</div>}
        </div>
      </div>

      <form className="space-y-2 border-t border-border p-3" onSubmit={(e) => { e.preventDefault(); void ask(text); }}>
        {create && !wizardOpen && !showRadar && (
          <button type="button" className="flex cursor-pointer items-center gap-1 rounded-full bg-primary px-3 py-1 text-xs font-semibold text-primary-foreground" onClick={() => openWizard(create)}>
            <Plus className="size-3" />{createLabel}
          </button>
        )}
        {web && <input className={inputClass} maxLength={400} placeholder="Tema público para pesquisar na web" aria-label="Tema da pesquisa" value={topic} onChange={(e) => setTopic(e.target.value)} />}
        {!!files.length && (
          <div className="flex flex-wrap gap-2 text-xs">
            {files.map((f, i) => (
              <span key={`${f.name}-${i}`} className="flex items-center gap-1 rounded-full border border-border px-2 py-1">
                📎 {f.name}
                <button type="button" aria-label={`Remover ${f.name}`} className="cursor-pointer" onClick={() => setFiles((all) => all.filter((_, n) => n !== i))}><X className="size-3" /></button>
              </span>
            ))}
          </div>
        )}
        <div className="rounded-2xl border border-border bg-card p-2 focus-within:border-primary">
          <textarea ref={input} rows={2} placeholder={`Pergunte à ${AI_NAME}`} aria-label="Pergunta" value={text}
            className="no-scrollbar w-full resize-none bg-transparent px-1 text-sm outline-none placeholder:text-muted-foreground"
            onChange={(e) => setText(e.target.value)}
            onKeyDown={(e) => {
              // Enter envia no computador; no celular ele quebra a linha.
              if (e.key === "Enter" && !e.shiftKey && !e.nativeEvent.isComposing && window.matchMedia("(pointer: fine)").matches) {
                e.preventDefault();
                void ask(text);
              }
            }} />
          <div className="flex items-center gap-1">
            <button type="button" aria-pressed={deep} title="Modo profundo" className={tool(deep)} onClick={() => setDeep(!deep)}>
              <Brain className="size-4" />{deep && "Profundo"}
            </button>
            <button type="button" aria-pressed={web} disabled={!canSearch} className={tool(web)} onClick={() => setWeb(!web)}
              title={`Pesquisar na web (${status.data?.research_daily ?? 0}/${status.data?.researchDailyLimit ?? 5} hoje)`}>
              <Globe className="size-4" />{web && `${status.data?.research_daily ?? 0}/${status.data?.researchDailyLimit ?? 5}`}
            </button>
            <label className={tool(!!files.length)} title="Anexar">
              <Paperclip className="size-4" />
              <input type="file" accept={ACCEPT} aria-label="Anexar" className="sr-only" disabled={!enabled || !!sending || files.length >= 3}
                onChange={(e) => { void attach(e.target.files?.[0]); e.target.value = ""; }} />
            </label>
            <button type="submit" aria-label="Enviar" disabled={!enabled || !text.trim() || !!sending}
              className="ml-auto flex size-8 cursor-pointer items-center justify-center rounded-full bg-primary text-primary-foreground disabled:cursor-default disabled:opacity-40">
              {sending ? <Loader2 className="size-4 animate-spin" /> : <ArrowUp className="size-4" />}
            </button>
          </div>
        </div>
      </form>
    </>
  );
}
