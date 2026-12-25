"use client";

// Botão flutuante da Imob IA em todas as telas (infra_copilot.dart).
import { Bot, X } from "lucide-react";
import { usePathname } from "next/navigation";
import { useState } from "react";
import { AI_NAME, CopilotChat } from "./CopilotChat";
import { MENU, type MenuItem } from "./menu";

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
  return (
    <>
      {!open && (
        <button type="button" aria-label={AI_NAME} title={AI_NAME} onClick={() => { setOpen(true); setUsed(true); }}
          className="fixed right-4 bottom-4 z-40 flex size-14 cursor-pointer items-center justify-center rounded-full bg-primary text-primary-foreground shadow-lg hover:opacity-90">
          <Bot className="size-6" />
        </button>
      )}
      {used && (
        <div role="dialog" aria-label={AI_NAME} hidden={!open}
          className="fixed inset-0 z-50 flex flex-col border-border bg-background sm:inset-auto sm:right-4 sm:bottom-4 sm:h-[min(680px,calc(100vh-2rem))] sm:w-[420px] sm:rounded-xl sm:border sm:shadow-2xl">
          <div className="flex items-center justify-between border-b border-border px-4 py-2">
            <p className="font-bold">{AI_NAME}</p>
            <button type="button" aria-label="Fechar" className="cursor-pointer rounded-lg p-1 hover:bg-muted" onClick={() => setOpen(false)}>
              <X className="size-4" />
            </button>
          </div>
          <div className="flex-1 space-y-3 overflow-y-auto px-3 pt-3">
            <CopilotChat screen={screenName(path)} />
          </div>
        </div>
      )}
    </>
  );
}
