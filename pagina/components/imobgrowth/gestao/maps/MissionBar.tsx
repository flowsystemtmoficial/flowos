"use client";

// Missão do funil presencial: tamanho da lista e ritmo de abordagem do dia.
import Link from "next/link";
import { Card } from "../../app/ui";
import { Progress } from "../parts";

export const DAILY_TARGET = 20;

export function MissionBar({ goal, done, today, funnelId }: { goal: number; done: number | null; today: number; funnelId?: string }) {
  const left = done == null ? 0 : Math.max(0, goal - done);
  return (
    <Card className="grid gap-4 border-primary/30 bg-gradient-to-r from-primary/15 to-transparent md:grid-cols-[2fr_1fr]">
      <div className="space-y-2">
        <div className="flex flex-wrap items-baseline justify-between gap-2">
          <span className="text-xs font-bold uppercase tracking-wider text-primary">Missão · Lista de contatos</span>
          <Link className="text-xs text-primary" href={funnelId ? `/gestao/funil-de-vendas/${funnelId}` : "/gestao/funil-de-vendas"}>Ver funil</Link>
        </div>
        <div className="flex items-baseline gap-2">
          <span className="text-3xl font-bold tabular-nums">{done ?? "…"}</span>
          <span className="text-sm text-muted-foreground">
            de {goal} com celular no CRM{done == null ? "" : left ? ` · faltam ${left}` : " · meta batida, hora de abordar"}
          </span>
        </div>
        <Progress done={Math.min(done ?? 0, goal)} total={goal} />
      </div>
      <div className="space-y-2">
        <span className="text-xs font-bold uppercase tracking-wider text-muted-foreground">Abordados hoje</span>
        <div className="flex items-baseline gap-2">
          <span className="text-3xl font-bold tabular-nums">{today}</span>
          <span className="text-sm text-muted-foreground">de {DAILY_TARGET}</span>
        </div>
        <Progress done={Math.min(today, DAILY_TARGET)} total={DAILY_TARGET} color="#10B981" />
      </div>
    </Card>
  );
}
