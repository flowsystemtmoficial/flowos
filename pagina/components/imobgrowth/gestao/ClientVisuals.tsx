"use client";

// Peças visuais de um cliente, usadas na lista e na tela do cliente.
import { health, signals, type AdminTenant } from "@/lib/imob-gestao/tenants";
import { cn } from "@/lib/utils";
import { Avatar } from "./parts";

/** Avatar com anel: quanto dos 3 sinais de saúde o cliente cumpre. */
export function HealthAvatar({ t }: { t: AdminTenant }) {
  const checks = signals(t);
  const ring = (checks.filter(([, ok]) => ok).length / checks.length) * 360;
  return (
    <span className="shrink-0 rounded-full p-[3px]" title={checks.map(([l, ok]) => `${ok ? "✓" : "✗"} ${l}`).join("\n")}
      style={{ background: `conic-gradient(${health(t).color} ${ring}deg, var(--muted) 0deg)` }}>
      <span className="block rounded-full bg-card p-0.5">
        <Avatar name={t.name} url={t.logoUrl} />
      </span>
    </span>
  );
}

/** Imóveis → no site → cliques → leads, com o gargalo em âmbar. */
export function Funnel({ t }: { t: AdminTenant }) {
  const published = t.publishedCount ?? 0;
  const steps: [string, number][] = [
    ["Imóveis", t.propertyCount ?? 0],
    ["No site", published],
    ["Cliques no mês", t.whatsappClicksMonth ?? 0],
    ["Leads no mês", t.leadsMonth ?? 0],
  ];
  // Gargalo: a primeira etapa zerada; sem zero, poucos imóveis no site.
  const zero = steps.findIndex(([, n]) => n === 0);
  const bottleneck = zero >= 0 ? zero : published < 5 ? 1 : -1;
  return (
    <div className="grid grid-cols-4 gap-1.5">
      {steps.map(([label, n], i) => (
        <div key={label}
          className={cn("rounded-xl border p-2 text-center", i === bottleneck ? "border-amber-500/60 bg-amber-500/10" : "border-border bg-muted/40")}>
          <div className={cn("text-xl font-bold", i === bottleneck && "text-amber-500")}>{n}</div>
          <div className="text-[11px] leading-tight text-muted-foreground">{label}</div>
        </div>
      ))}
    </div>
  );
}
