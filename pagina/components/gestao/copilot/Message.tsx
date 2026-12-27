"use client";

// Como a conversa aparece: o orbe da Imob IA, o texto em Markdown, a pesquisa e os recibos do que foi gravado.
import { CheckCircle2, Copy, Sparkles } from "lucide-react";
import { motion, useReducedMotion } from "motion/react";
import Link from "next/link";
import ReactMarkdown from "react-markdown";
import remarkGfm from "remark-gfm";
import { toast } from "sonner";
import { list, obj, str, type Obj } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { copy } from "@/components/imobgrowth/app/ui";

export function Orb({ className, busy }: { className?: string; busy?: boolean }) {
  const still = useReducedMotion();
  return (
    <span className={cn("relative flex size-8 shrink-0 items-center justify-center", className)}>
      <motion.span aria-hidden className="absolute inset-0 rounded-full bg-primary blur-md"
        animate={still ? { opacity: 0.35 } : { opacity: [0.25, 0.6, 0.25], scale: [0.95, busy ? 1.3 : 1.1, 0.95] }}
        transition={still ? undefined : { duration: busy ? 1.1 : 3, repeat: Infinity, ease: "easeInOut" }} />
      <span className="relative flex size-full items-center justify-center rounded-full bg-gradient-to-br from-primary to-primary/60 text-primary-foreground">
        <Sparkles className="size-1/2" />
      </span>
    </span>
  );
}

const PROSE = cn(
  "break-words text-sm leading-relaxed [&>*+*]:mt-2",
  "[&_h1]:text-base [&_h1]:font-bold [&_h2]:text-base [&_h2]:font-bold [&_h3]:font-bold",
  "[&_ul]:list-disc [&_ul]:pl-5 [&_ol]:list-decimal [&_ol]:pl-5 [&_li+li]:mt-1",
  "[&_a]:text-primary [&_a]:underline [&_code]:rounded [&_code]:bg-muted [&_code]:px-1",
  "[&_blockquote]:border-l-2 [&_blockquote]:border-primary [&_blockquote]:pl-3 [&_blockquote]:text-muted-foreground",
  "[&_th]:border [&_th]:border-border [&_th]:bg-muted [&_th]:px-2 [&_th]:py-1 [&_th]:text-left",
  "[&_td]:border [&_td]:border-border [&_td]:px-2 [&_td]:py-1",
  // O painel é estreito: tabela e código quebram a linha em vez de rolar para o lado.
  "[&_th]:[overflow-wrap:anywhere] [&_td]:[overflow-wrap:anywhere] [&_pre]:whitespace-pre-wrap",
);

export function Markdown({ text }: { text: string }) {
  return (
    <div className={PROSE}>
      <ReactMarkdown
        remarkPlugins={[remarkGfm]}
        // Sem imagens: um endereço de imagem escrito pelo modelo seria buscado sozinho pelo navegador.
        disallowedElements={["img"]}
        components={{
          a: ({ href, children }) => <a href={href} target="_blank" rel="noopener noreferrer">{children}</a>,
          table: ({ children }) => <table className="w-full text-xs">{children}</table>,
        }}
      >
        {text}
      </ReactMarkdown>
    </div>
  );
}

function Research({ research }: { research: Obj }) {
  if (!str(research.topic)) return null;
  return (
    <details className="rounded-lg border border-border p-2 text-xs">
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

// A rota que o servidor devolve é a do app Flutter; aqui vale a tela do painel.
const SCREEN_OF: Record<string, string> = {
  infra_salvar_nicho: "/gestao/nichos", infra_salvar_dor: "/gestao/dores", infra_criar_tarefa: "/gestao/tarefas",
  infra_salvar_persona: "/gestao/personas", infra_salvar_oferta: "/gestao/oferta", infra_salvar_camada: "/gestao/infraestrutura",
  infra_conectar_modulo: "/gestao/modulos", infra_salvar_funil: "/gestao/funil-de-vendas", infra_salvar_manual: "/gestao/manuais",
  infra_adicionar_custo: "/gestao/financeiro", infra_adicionar_custo_cliente: "/gestao/financeiro",
};

export const UserMessage = ({ text }: { text: string }) => (
  <p className="ml-10 w-fit max-w-[85%] justify-self-end whitespace-pre-wrap break-words rounded-2xl rounded-br-md bg-primary/15 px-3 py-2 text-sm">{text}</p>
);

export function AiMessage({ message, onSuggestion }: { message: Obj; onSuggestion?: (prompt: string) => void }) {
  const sources = list(message.sources);
  const done = sources.filter((s) => str(s.source).startsWith("action:"));
  const suggestions = onSuggestion ? sources.filter((s) => s.source === "suggestion:prompt") : [];
  const body = str(message.body);
  return (
    <div className="group flex gap-2">
      <Orb className="mt-0.5 size-6" />
      <div className="min-w-0 flex-1 space-y-2">
        <Markdown text={body} />
        <Research research={obj(message.research)} />
        {done.map((s) => {
          const href = SCREEN_OF[str(s.source).slice("action:".length)];
          return (
            <div key={str(s.id)} className="flex items-start gap-2 rounded-xl border border-emerald-500/40 bg-emerald-500/10 p-2 text-xs">
              <CheckCircle2 className="size-4 shrink-0 text-emerald-500" />
              <span className="min-w-0 flex-1 break-words">{str(s.label)}</span>
              {href && <Link href={href} className="shrink-0 font-semibold text-primary">Abrir</Link>}
            </div>
          );
        })}
        {!!suggestions.length && (
          <div className="flex flex-wrap gap-2">
            {suggestions.map((s) => (
              <button key={str(s.id)} type="button" className="cursor-pointer rounded-full border border-primary/50 px-3 py-1.5 text-left text-xs font-semibold hover:bg-primary/15"
                onClick={() => onSuggestion?.(str(s.title))}>
                {str(s.label)}
              </button>
            ))}
          </div>
        )}
        <button type="button" aria-label="Copiar resposta" title="Copiar resposta"
          className="cursor-pointer rounded p-1 text-muted-foreground hover:bg-muted sm:opacity-0 sm:group-hover:opacity-100 sm:focus-visible:opacity-100"
          onClick={() => void copy(body, toast.success)}>
          <Copy className="size-3.5" />
        </button>
      </div>
    </div>
  );
}
