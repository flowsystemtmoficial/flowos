"use client";

// Rota de lançamento: o checklist em três frentes, com o quanto falta em cada uma.
import { Check } from "lucide-react";
import { cn } from "@/lib/utils";
import { Card } from "../../app/ui";
import { Progress } from "../parts";
import type { CheckGroup, useChecklist } from "../product";

export const CHECKLIST_KEY = "imob_app_checklist_v1";

export const CHECKLIST: CheckGroup[] = [
  ["Produto", [
    ["onboarding", "Onboarding do corretor", "Primeiro acesso guiado até a primeira captação."],
    ["push", "Notificações push", "Aviso de lead novo, follow-up e resposta de cliente."],
    ["deeplinks", "Deep links", "Abrir lead/conversa direto do WhatsApp e do e-mail."],
  ]],
  ["Marca e lojas", [
    ["icone", "Ícone e splash", "Identidade final do app em todas as densidades."],
    ["play", "Google Play", "Ficha da loja, screenshots e faixa de teste interno."],
  ]],
  ["Confiança e dados", [
    ["termos", "Termos e privacidade (LGPD)", "Links publicados no app e nas lojas."],
    ["analytics", "Analytics de uso", "Eventos de ativação e retenção do app."],
  ]],
];

const STATES = ["Pendente", "Andamento", "Feito"];

export function LaunchRoadmap({ list }: { list: ReturnType<typeof useChecklist> }) {
  return (
    <div className="grid gap-3 lg:grid-cols-3">
      {list.groups.map(([group, items]) => {
        const done = items.filter(([id]) => list.checks[id] === 2).length;
        return (
          <Card key={group} className="space-y-3">
            <div className="space-y-2">
              <div className="flex items-baseline justify-between gap-2">
                <h3 className="font-bold">{group}</h3>
                <span className="text-xs text-muted-foreground">{done}/{items.length}</span>
              </div>
              <Progress done={done} total={items.length} color={done === items.length ? "#10B981" : undefined} />
            </div>
            <ol>
              {items.map(([id, title, detail], i) => {
                const state = list.checks[id] ?? 0;
                return (
                  <li key={id} className="relative flex gap-3 pb-4 last:pb-0">
                    {i < items.length - 1 && <span aria-hidden className="absolute bottom-0 left-[9px] top-5 w-px bg-border" />}
                    <span aria-hidden
                      className={cn("mt-0.5 flex size-5 shrink-0 items-center justify-center rounded-full border-2",
                        state === 2 ? "border-emerald-500 bg-emerald-500 text-white" : state === 1 ? "border-primary bg-primary/20" : "border-border")}>
                      {state === 2 && <Check className="size-3" />}
                    </span>
                    <div className="min-w-0">
                      <div className={cn("text-sm font-semibold", state === 2 && "text-muted-foreground line-through")}>{title}</div>
                      <div className="text-xs text-muted-foreground">{detail}</div>
                      <div className="mt-1 flex flex-wrap gap-1">
                        {STATES.map((label, value) => (
                          <button key={label} type="button" aria-pressed={state === value} onClick={() => list.set(id, value)}
                            className={cn("cursor-pointer rounded-full border px-2 py-0.5 text-xs", state === value ? "border-primary bg-primary/15 font-semibold" : "border-border text-muted-foreground")}>
                            {label}
                          </button>
                        ))}
                      </div>
                    </div>
                  </li>
                );
              })}
            </ol>
          </Card>
        );
      })}
    </div>
  );
}
