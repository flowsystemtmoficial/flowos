"use client";

import { MessageCircle } from "lucide-react";
import Link from "next/link";
import { Card, Pill } from "@/components/imobgrowth/app/ui";
import { money, whatsappUrl } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { PLAN_NAMES, SITUATION, day, type Restaurant } from "./data";
import { TEMPERATURES, idleLabel, plays, seats, temperature, variation } from "./salon";

// Posição das cadeiras em volta da mesa: cima, direita, baixo, esquerda.
const CHAIRS = [
  { x: 30, y: 2, width: 20, height: 9 },
  { x: 69, y: 30, width: 9, height: 20 },
  { x: 30, y: 69, width: 20, height: 9 },
  { x: 2, y: 30, width: 9, height: 20 },
];

/** Mesa vista de cima: cada cadeira acesa é um sinal que o cliente cumpre. */
function Table({ r }: { r: Restaurant }) {
  const { color } = TEMPERATURES[temperature(r)];
  const list = seats(r);
  const title = list.map(([label, ok]) => `${ok ? "✓" : "✗"} ${label}`).join("\n");
  return (
    <svg viewBox="0 0 80 80" className="size-20 shrink-0" role="img" aria-label={title}>
      <title>{title}</title>
      {CHAIRS.map((chair, i) => (
        <rect key={i} {...chair} rx={4} className={list[i][1] ? undefined : "fill-muted"} fill={list[i][1] ? color : undefined} />
      ))}
      <circle cx={40} cy={40} r={24} className="fill-card" stroke={color} strokeWidth={3} />
      <circle cx={40} cy={40} r={18} fill={color} opacity={0.15} />
      <text x={40} y={40} textAnchor="middle" dominantBaseline="central" fill={color} fontSize={20} fontWeight={800}>
        {(r.nome[0] ?? "?").toUpperCase()}
      </text>
    </svg>
  );
}

function Sparkline({ values, color }: { values: number[]; color: string }) {
  const max = Math.max(...values, 1);
  const points = values.map((v, i) => `${(i / Math.max(values.length - 1, 1)) * 100},${30 - (v / max) * 28}`).join(" ");
  return (
    <svg viewBox="0 0 100 32" preserveAspectRatio="none" className="h-10 w-full" aria-hidden>
      <polygon points={`0,32 ${points} 100,32`} fill={color} opacity={0.14} />
      <polyline points={points} fill="none" stroke={color} strokeWidth={1.5} vectorEffect="non-scaling-stroke" />
    </svg>
  );
}

export function TableCard({ r }: { r: Restaurant }) {
  const temp = TEMPERATURES[temperature(r)];
  const situation = SITUATION[r.pagamento ?? "expirado"] ?? SITUATION.expirado;
  const change = variation(r.receita30d ?? 0, r.receitaAnterior30d);
  const next = plays(r)[0];
  const phone = whatsappUrl(r.whatsapp);
  const href = `/gestao/clientes/${r.slug}`;

  return (
    <Card className={cn("space-y-3 transition hover:-translate-y-0.5 hover:border-primary/60 hover:shadow-lg", r.suspenso && "opacity-70")}>
      <Link href={href} className="flex items-center gap-3">
        <Table r={r} />
        <div className="min-w-0 flex-1">
          <p className="truncate font-bold">{r.nome}</p>
          <p className="truncate text-xs text-muted-foreground">{r.city ? `${r.city} · ` : ""}{r.slug}</p>
          <p className="text-xs text-muted-foreground">
            {PLAN_NAMES[r.plano === "GrillOsPlan.allAccess" ? "premium" : "basic"]} · <b className="text-foreground">{money(r.mensalidade ?? 0)}</b>
          </p>
          <div className="mt-1">
            {r.suspenso ? <Pill color="#94A3B8">Mesa fechada</Pill> : <Pill color={situation.color}>{situation.label}</Pill>}
          </div>
        </div>
      </Link>

      <div>
        {r.serie30d && <Sparkline values={r.serie30d} color={temp.color} />}
        <div className="flex flex-wrap items-baseline justify-between gap-x-2 text-xs text-muted-foreground">
          <span><b className="text-sm text-foreground">{money(r.receita30d ?? 0)}</b> · {r.vendas30d ?? 0} vendas em 30 dias</span>
          {change !== null && (
            <span className={cn("font-semibold", change < 0 ? "text-red-500" : "text-emerald-500")}>{change >= 0 ? "▲" : "▼"} {Math.abs(change)}%</span>
          )}
        </div>
      </div>

      <p className="text-xs font-semibold" style={{ color: temp.color }} title={`Última venda: ${day(r.ultimaVenda)}`}>
        {temp.icon} {idleLabel(r)}
      </p>

      <div className="border-t border-border pt-3">
        <p className="text-xs font-semibold" style={next ? { color: next.color } : undefined}>
          {next ? `Próxima jogada: ${next.title}` : "Sem pendências"}
        </p>
        <div className="mt-2 flex gap-2">
          {phone && (
            <a href={next?.whatsapp ?? phone} target="_blank" rel="noreferrer"
              className="inline-flex flex-1 items-center justify-center gap-1.5 rounded-lg border border-emerald-500/40 px-3 py-1.5 text-xs font-semibold text-emerald-500 hover:bg-emerald-500/10">
              <MessageCircle className="size-3.5" /> WhatsApp
            </a>
          )}
          <Link href={href} className="inline-flex flex-1 items-center justify-center rounded-lg bg-primary px-3 py-1.5 text-xs font-semibold text-primary-foreground hover:opacity-90">
            Abrir mesa
          </Link>
        </div>
      </div>
    </Card>
  );
}
