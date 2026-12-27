"use client";

import { ChevronRight, MessageCircle } from "lucide-react";
import Link from "next/link";
import { plays } from "@/lib/gestao/plays";
import { fee, isActive, isDemo, isPaying, money, type AdminTenant } from "@/lib/gestao/tenants";
import { Card } from "@/components/imobgrowth/app/ui";

const SHOWN = 5;

/** Faixa de comando e as próximas jogadas da carteira (a demo fica de fora). */
export function ClientRadar({ tenants }: { tenants: AdminTenant[] }) {
  const real = tenants.filter((t) => !isDemo(t));
  const active = real.filter(isActive).length;
  const mrr = real.filter(isPaying).reduce((s, t) => s + fee(t), 0);
  const all = real
    .flatMap((t) => plays(t).map((play) => ({ t, play })))
    .sort((a, b) => a.play.rank - b.play.rank || fee(b.t) - fee(a.t));

  return (
    <Card className="overflow-hidden bg-linear-to-br from-primary/15 via-card to-card p-0">
      <div className="flex flex-wrap items-baseline justify-between gap-2 px-4 pt-4">
        <h2 className="text-lg font-bold tracking-tight">Suas próximas jogadas</h2>
        <p className="text-xs text-muted-foreground">
          {active} {active === 1 ? "cliente ativo" : "clientes ativos"} · <b className="text-foreground">{money(mrr)}</b>/mês ·{" "}
          {all.length} {all.length === 1 ? "jogada pendente" : "jogadas pendentes"}
        </p>
      </div>
      {all.length === 0 ? (
        <p className="px-4 py-5 text-sm text-muted-foreground">Carteira em dia. Hora de trazer o próximo cliente.</p>
      ) : (
        <ol className="mt-3 divide-y divide-border border-t border-border">
          {all.slice(0, SHOWN).map(({ t, play }, i) => (
            <li key={`${t.id}-${play.key}`} className="flex items-center gap-2 pr-3 hover:bg-muted/50">
              <Link href={`/gestao/clientes/${t.id}`} className="flex min-w-0 flex-1 items-center gap-3 py-2.5 pl-4">
                <span className="flex size-7 shrink-0 items-center justify-center rounded-full text-xs font-bold"
                  style={{ color: play.color, backgroundColor: `${play.color}22` }}>
                  {i + 1}
                </span>
                <span className="min-w-0 flex-1">
                  <span className="block text-sm font-semibold">{play.title}</span>
                  <span className="block truncate text-xs text-muted-foreground">{t.name} · {play.detail}</span>
                </span>
                <ChevronRight className="size-4 shrink-0 text-muted-foreground" />
              </Link>
              {play.whatsapp && (
                <a href={play.whatsapp} target="_blank" rel="noreferrer"
                  className="inline-flex shrink-0 items-center gap-1.5 rounded-lg border border-border px-2.5 py-1.5 text-xs font-semibold hover:bg-muted">
                  <MessageCircle className="size-3.5" />
                  <span className="sr-only sm:not-sr-only">WhatsApp</span>
                </a>
              )}
            </li>
          ))}
        </ol>
      )}
    </Card>
  );
}
