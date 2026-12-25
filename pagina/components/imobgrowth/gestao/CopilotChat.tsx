"use client";

// Conversa com a Imob IA: a mesma do mentor no app antigo, filtrada pelo papel da infra.
// Usada na tela própria e no botão flutuante.
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { Paperclip, X } from "lucide-react";
import { useState } from "react";
import { toast } from "sonner";
import { action, mutate, query } from "@/lib/imob-app/api";
import { IMOB_AI_PROMPT, STARTERS } from "@/lib/imob-gestao/copilot-prompt";
import { list, obj, str, type Obj } from "@/lib/imob-gestao/mapping";
import { Btn, Card, QueryState, inputClass } from "../app/ui";

export const AI_NAME = "Imob IA";
const ROLE = "Infraestrutura de IA · setor imobiliário brasileiro";
const ACCEPT = ".png,.jpg,.jpeg,.webp,.pdf,.mp3,.wav,.m4a,.ogg";
const MIME: Record<string, string> = {
  png: "image/png", jpg: "image/jpeg", jpeg: "image/jpeg", webp: "image/webp", pdf: "application/pdf",
  mp3: "audio/mpeg", wav: "audio/wav", m4a: "audio/mp4", ogg: "audio/ogg",
};
const MB = 1024 * 1024;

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

function Research({ research }: { research: Obj }) {
  if (!str(research.topic)) return null;
  return (
    <details className="mt-2 rounded-lg border border-border p-2 text-xs">
      <summary className="cursor-pointer font-semibold">Pesquisa na web: {str(research.topic)}{research.status === "searched" ? "" : " (sem resultado)"}</summary>
      <p className="mt-2 whitespace-pre-wrap break-words">{str(research.text)}</p>
      <ul className="mt-2 space-y-1">
        {list(research.sources).map((s) => (
          <li key={str(s.id)}>
            [{str(s.id)}]{" "}
            {/^https?:\/\//i.test(str(s.url)) ? <a href={str(s.url)} target="_blank" rel="noopener noreferrer" className="underline">{str(s.title)}</a> : str(s.title)}
          </li>
        ))}
      </ul>
      {!!str(research.suggestions) && (
        <iframe title="Sugestões de pesquisa do Google" sandbox="allow-popups allow-popups-to-escape-sandbox" srcDoc={str(research.suggestions)} className="mt-2 h-16 w-full border-0" />
      )}
    </details>
  );
}

/** `screen`: tela aberta, para a IA saber do que se trata o pedido. */
export function CopilotChat({ screen = "" }: { screen?: string }) {
  const client = useQueryClient();
  const [text, setText] = useState("");
  const [sending, setSending] = useState("");
  const [files, setFiles] = useState<Attachment[]>([]);
  const [topic, setTopic] = useState("");
  const [web, setWeb] = useState(false);
  const [deep, setDeep] = useState(false);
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

  const ask = async (input: string) => {
    const question = input.trim();
    if (!question || sending || !enabled || !chat.data) return;
    if (question.length > 3000) return void toast.error("A pergunta tem mais de 3.000 caracteres.");
    if (web && !topic.trim()) return void toast.error("Informe um tema público para pesquisar.");
    const sent = files;
    setSending(sent.length ? `${question}\n📎 ${sent.map((f) => f.name).join(", ")}` : question);
    setText("");
    setFiles([]);
    try {
      const sessionId = chat.data.sessionId || str((await mutate<Obj>("ai:triforceMentorCreate", { title: `[${AI_NAME}] ${question}`, focus: "business" })).id);
      const where = screen ? `\nTELA ABERTA PELO USUÁRIO AGORA: ${screen}. Se o pedido não disser do que se trata, é sobre essa tela.` : "";
      await action("ai:triforceMentorAsk", {
        sessionId, requestId: crypto.randomUUID(), focus: "business", infraKey: "imobgrowth", deepMode: deep,
        question: `[PAPEL ATIVO: ${AI_NAME} (${ROLE})]\n${IMOB_AI_PROMPT}${where}\n\nSOLICITAÇÃO:\n${question}`,
        ...(web ? { researchTopic: topic.trim() } : {}),
        ...(sent.length ? { attachments: sent.map(({ name, mimeType, data }) => ({ name, mimeType, data })) } : {}),
      });
    } catch (e) {
      toast.error((e as Error).message);
      setText(question);
      setFiles(sent);
    }
    // A IA pode ter gravado dados: atualiza tudo.
    await client.invalidateQueries();
    setSending("");
  };

  const clear = async () => {
    if (!window.confirm("Apagar a conversa inteira? Somem as mensagens de TODOS os papéis do mentor, não só da Imob IA. Os dados da infraestrutura continuam.")) return;
    try {
      await mutate("ai:triforceMentorDelete", { sessionId: chat.data?.sessionId || "supremo" });
    } catch (e) {
      toast.error((e as Error).message);
    }
    await client.invalidateQueries({ queryKey: ["imobAiChat"] });
  };

  const toggle = (on: boolean) => `cursor-pointer rounded-full border px-3 py-1 text-xs ${on ? "border-primary bg-primary/15 font-semibold" : "border-border text-muted-foreground"}`;

  return (
    <>
      <QueryState q={status} />
      <QueryState q={chat} />
      {status.data && !enabled && <p className="text-sm text-muted-foreground">A IA não está habilitada para esta conta.</p>}
      {chat.data && !messages.length && !sending && (
        <div className="flex flex-col items-start gap-2">
          {STARTERS.map((s) => <Btn key={s} variant="ghost" disabled={!enabled} onClick={() => void ask(s)}>{s}</Btn>)}
        </div>
      )}
      <div className="space-y-3">
        {messages.map((m, i) => (
          <Card key={str(m.id) || i} className={m.role === "user" ? "ml-8 bg-primary/10" : "mr-8"}>
            <p className="whitespace-pre-wrap break-words text-sm">{m.role === "user" ? shown(str(m.body)) : str(m.body)}</p>
            {m.role !== "user" && <Research research={obj(m.research)} />}
            {list(m.sources).filter((s) => str(s.source).startsWith("action:")).map((s) => (
              <p key={str(s.id)} className="mt-2 text-xs text-muted-foreground">✓ {str(s.label)}</p>
            ))}
            {i === messages.length - 1 && (
              <div className="mt-2 flex flex-wrap gap-2">
                {list(m.sources).filter((s) => s.source === "suggestion:prompt").map((s) => (
                  <Btn key={str(s.id)} variant="ghost" disabled={!!sending} onClick={() => void ask(str(s.title))}>{str(s.label)}</Btn>
                ))}
              </div>
            )}
          </Card>
        ))}
        {sending && (
          <>
            <Card className="ml-8 bg-primary/10"><p className="whitespace-pre-wrap text-sm">{sending}</p></Card>
            <Card className="mr-8"><p className="text-sm text-muted-foreground">Pensando…</p></Card>
          </>
        )}
      </div>
      <form className="sticky bottom-0 space-y-2 bg-background py-2" onSubmit={(e) => { e.preventDefault(); void ask(text); }}>
        <div className="flex flex-wrap items-center gap-2">
          <button type="button" aria-pressed={deep} className={toggle(deep)} onClick={() => setDeep(!deep)}>Modo profundo</button>
          <button type="button" aria-pressed={web} disabled={!canSearch} className={toggle(web)} onClick={() => setWeb(!web)}>
            Pesquisar na web ({status.data?.research_daily ?? 0}/{status.data?.researchDailyLimit ?? 5} hoje)
          </button>
          <label className={toggle(!!files.length)}>
            <Paperclip className="mr-1 inline size-3" />Anexar
            <input type="file" accept={ACCEPT} className="sr-only" disabled={!enabled || !!sending || files.length >= 3}
              onChange={(e) => { void attach(e.target.files?.[0]); e.target.value = ""; }} />
          </label>
          {!!messages.length && (
            <button type="button" className={`${toggle(false)} ml-auto`} disabled={!!sending} onClick={() => void clear()}>Limpar conversa</button>
          )}
        </div>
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
        <div className="flex gap-2">
          <textarea className={inputClass} rows={2} placeholder={`Pergunte à ${AI_NAME}`} aria-label="Pergunta" value={text} onChange={(e) => setText(e.target.value)} />
          <Btn type="submit" loading={!!sending} disabled={!enabled || !text.trim()}>Enviar</Btn>
        </div>
      </form>
    </>
  );
}
