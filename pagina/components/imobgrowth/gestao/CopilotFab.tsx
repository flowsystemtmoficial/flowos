"use client";

// Botão flutuante da Imob IA em todas as telas (infra_copilot.dart).
import { usePathname } from "next/navigation";
import { useEffect, useRef, useState } from "react";
import { cn } from "@/lib/utils";
import { AI_NAME, CopilotChat } from "./CopilotChat";
import { Orb } from "./copilot/Message";
import { MENU, type MenuItem } from "./menu";

/** Disparado na `window` para abrir o chat com um texto já escrito (`detail`), sem enviar. */
export const ASK_AI_EVENT = "imob:ask-ai";

/** "Grupo › Item" do menu que corresponde à rota. */
function screenName(path: string, items: MenuItem[] = MENU, trail: string[] = []): string {
  for (const item of items) {
    if (item.children) {
      const found = screenName(path, item.children, [...trail, item.label]);
      if (found) return found;
    } else if (item.href && (item.exact ? path === item.href : path.startsWith(item.href))) return [...trail, item.label].join(" › ");
  }
  return "";
}

export function CopilotFab() {
  const path = usePathname();
  const [open, setOpen] = useState(false);
  // Fechado depois de aberto, continua montado: um pedido em andamento não se perde.
  const [used, setUsed] = useState(false);
  const [draft, setDraft] = useState<{ id: number; text: string }>();
  const [expanded, setExpanded] = useState(false);
  // Foco no painel ao abrir, para o Esc fechar.
  const panel = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (open) panel.current?.focus();
  }, [open]);

  useEffect(() => {
    const onAsk = (e: Event) => {
      setDraft({ id: e.timeStamp, text: (e as CustomEvent<string>).detail });
      setOpen(true);
      setUsed(true);
    };
    window.addEventListener(ASK_AI_EVENT, onAsk);
    return () => window.removeEventListener(ASK_AI_EVENT, onAsk);
  }, []);

  return (
    <>
      {!open && (
        <button type="button" aria-label={AI_NAME} title={AI_NAME} onClick={() => { setOpen(true); setUsed(true); }}
          className="fixed right-4 bottom-4 z-40 cursor-pointer rounded-full shadow-lg transition hover:scale-105">
          <Orb className="size-14" />
        </button>
      )}
      {used && (
        <div ref={panel} role="dialog" aria-label={AI_NAME} hidden={!open} tabIndex={-1}
          onKeyDown={(e) => { if (e.key === "Escape") setOpen(false); }}
          className={cn(
            "fixed inset-0 z-50 flex flex-col overflow-hidden border-border bg-background outline-none sm:inset-auto sm:right-4 sm:bottom-4 sm:rounded-2xl sm:border sm:shadow-2xl sm:shadow-primary/20",
            // Sem isto o `flex` venceria o atributo `hidden`.
            !open && "hidden",
            expanded ? "sm:h-[calc(100vh-2rem)] sm:w-[min(760px,calc(100vw-2rem))]" : "sm:h-[min(680px,calc(100vh-2rem))] sm:w-[420px]",
          )}>
          <CopilotChat screen={screenName(path)} path={path} draft={draft}
            expanded={expanded} onExpand={() => setExpanded(!expanded)} onClose={() => setOpen(false)} />
        </div>
      )}
    </>
  );
}
