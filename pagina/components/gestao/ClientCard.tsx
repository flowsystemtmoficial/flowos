"use client";

import Link from "next/link";
import { plays } from "@/lib/gestao/plays";
import {
  PAYMENT, PAYMENT_COLOR, fee, health, isActive, isDemo, isPilot, lastSeenLabel, money, onboarding, paymentOf,
  siteUrl, type AdminTenant,
} from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Card, Pill } from "@/components/imobgrowth/app/ui";
import { Funnel, HealthAvatar } from "./ClientVisuals";

export function ClientCard({ t }: { t: AdminTenant }) {
  const h = health(t);
  const steps = onboarding(t);
  const done = steps.filter(([, ok]) => ok).length;
  const missing = steps.filter(([, ok]) => !ok).map(([label]) => label.toLowerCase());
  const next = plays(t)[0];

  return (
    <Link href={`/gestao/clientes/${t.id}`} className="group block min-w-0 rounded-2xl lg:only:col-span-2">
      <Card className="flex h-full flex-col gap-4 transition-colors group-hover:border-primary group-focus-visible:border-primary">
        <div className="flex items-start gap-3">
          <HealthAvatar t={t} />
          <div className="min-w-0 flex-1">
            <div className="truncate text-base font-bold">{t.name}</div>
            <div className="truncate text-xs text-muted-foreground">
              {t.city ? `${t.city} · ` : ""}{siteUrl(t).replace("https://", "")}
            </div>
            <div className="mt-1.5 flex flex-wrap gap-1.5">
              <Pill color={h.color}>{h.label}</Pill>
              {isDemo(t) && <Pill color="#F59E0B">DEMO</Pill>}
              {!isActive(t) && <Pill color="#EF4444">SUSPENSO</Pill>}
              <Pill color={PAYMENT_COLOR[paymentOf(t)]}>{PAYMENT[paymentOf(t)] ?? paymentOf(t)}</Pill>
            </div>
          </div>
          <div className="shrink-0 text-right">
            <div className="text-xl font-bold">{money(fee(t))}</div>
            <div className="text-xs text-muted-foreground">
              {isPilot(t) ? "Piloto" : t.planName || "Sem plano"}{t.billingDay ? ` · dia ${t.billingDay}` : ""}
            </div>
          </div>
        </div>

        <Funnel t={t} />

        <div className="space-y-1.5">
          <div className="flex gap-1">
            {steps.map(([label, ok]) => (
              <span key={label} title={label} className={cn("h-1.5 flex-1 rounded-full", ok ? "bg-primary" : "bg-muted")} />
            ))}
          </div>
          <div className="text-xs text-muted-foreground">
            Onboarding {done}/{steps.length}{missing.length ? ` · falta ${missing.join(", ")}` : " · completo"}
          </div>
        </div>

        <div className="mt-auto flex flex-wrap items-center justify-between gap-2 border-t border-border pt-3 text-xs">
          <span className="font-semibold" style={next ? { color: next.color } : undefined}>
            {next ? `Próxima jogada: ${next.title}` : isDemo(t) ? "Conta de demonstração" : "Sem pendências"}
          </span>
          <span className="text-muted-foreground">{lastSeenLabel(t)}</span>
        </div>
      </Card>
    </Link>
  );
}
