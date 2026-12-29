"use client";

// Visão geral das dores: um cartão por nicho, com o foco primeiro e os demais pela perda mensal.
import { ArrowRight } from "lucide-react";
import Link from "next/link";
import { Card, Pill } from "@/components/imobgrowth/app/ui";
import type { Market } from "@/lib/gestao/business";
import { allNiches, list, monthlyLoss, obj, str, type NicheObj } from "@/lib/gestao/mapping";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";

const FREQUENCY: Record<string, string> = { alta: "Alta", media: "Média", baixa: "Baixa" };
const isFocus = (n: NicheObj) => (n.status === "foco" ? 1 : 0);

export function PainsBoard({ market }: { market: Market }) {
  const niches = allNiches(market)
    .filter((n) => n.status !== "arquivado")
    .sort((a, b) => isFocus(b) - isFocus(a) || monthlyLoss(b) - monthlyLoss(a));

  if (!niches.length) {
    return <p className="text-sm text-muted-foreground">Nenhum nicho mapeado. <Link href="/gestao/nichos" className="underline">Criar o primeiro</Link></p>;
  }

  return (
    <ul className="grid items-stretch gap-4 md:grid-cols-2 xl:grid-cols-3">
      {niches.map((n) => {
        const pains = list(obj(n.pain_map).pains);
        const loss = monthlyLoss(n);
        return (
          <li key={n.id}>
            <Link href={`/gestao/dores/${encodeURIComponent(n.id)}`} className="block h-full">
              <Card className={cn("flex h-full flex-col gap-3 transition-colors hover:border-primary", isFocus(n) && "border-primary/60 bg-primary/10")}>
                <div className="flex items-start justify-between gap-2">
                  <h2 className="min-w-0 font-bold">{str(n.name) || "Sem nome"}</h2>
                  {!!isFocus(n) && <Pill color="#10B981">Em foco</Pill>}
                </div>
                {loss > 0 ? (
                  <p className="text-3xl font-black tracking-tight tabular-nums text-red-500">
                    {money(loss)}<span className="ml-1.5 text-sm font-bold text-muted-foreground">por mês</span>
                  </p>
                ) : (
                  <p className="text-sm text-muted-foreground">Conta ainda não feita</p>
                )}
                {pains.length ? (
                  <ul className="space-y-1.5 text-sm">
                    {pains.slice(0, 3).map((p, i) => (
                      <li key={i} className="flex items-baseline justify-between gap-2">
                        <span className="min-w-0 truncate">{str(p.title) || "Sem título"}</span>
                        <span className="shrink-0 text-xs text-muted-foreground">{FREQUENCY[str(p.frequency)]}</span>
                      </li>
                    ))}
                  </ul>
                ) : (
                  <p className="text-sm text-muted-foreground">Sem dores mapeadas</p>
                )}
                <p className="mt-auto flex items-center justify-between gap-2 pt-1 text-xs font-bold">
                  <span className="text-muted-foreground">{pains.length} {pains.length === 1 ? "dor" : "dores"}</span>
                  <span className="flex items-center gap-1 text-primary">Abrir <ArrowRight className="size-3.5" /></span>
                </p>
              </Card>
            </Link>
          </li>
        );
      })}
    </ul>
  );
}
