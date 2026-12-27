"use client";

// Os 4 sinais do preço: cada um diz como está e qual é a próxima ação.
import { BadgeCheck, PiggyBank, Scale, TrendingUp, type LucideIcon } from "lucide-react";
import Link from "next/link";
import type { ReactNode } from "react";
import { money } from "@/lib/gestao/tenants";
import type { Plan } from "@/lib/gestao/plans";
import { Card } from "@/components/imobgrowth/app/ui";
import { LEVEL_COLOR, priceFor, roi, verdict, type Level, type Rival } from "./model";

export function Signals({ plan, gain, cost, once, rivals, soon, broken, onOffer }: {
  plan: Plan; gain: number; cost: number; once: number; rivals: Rival[]; soon: number; broken: string[]; onOffer: () => void;
}) {
  const price = plan.monthlyPrice;
  const value = roi(gain, plan.setupPrice, price);
  const left = price - cost;
  const gap = once - plan.setupPrice;
  const avg = rivals.length ? rivals.reduce((s, r) => s + r.price, 0) / rivals.length : 0;
  const diff = avg > 0 ? Math.round(((price - avg) / avg) * 100) : 0;
  const top = rivals.length ? rivals[rivals.length - 1].price : 0;

  return (
    <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
      <Signal icon={TrendingUp} title="Cliente ganha" level={gain > 0 ? verdict(value).level : "none"}
        value={gain > 0 ? `${value.toFixed(1).replace(".", ",")}x` : "—"}>
        {gain > 0 ? `Para manter 3x, cobre até ${money(priceFor(3, gain, plan.setupPrice))}.` : "Preencha a conta do nicho."}
      </Signal>

      <Signal icon={PiggyBank} title="Você lucra" level={cost <= 0 ? "warn" : left <= 0 ? "bad" : gap > 0 ? "warn" : "good"}
        value={cost <= 0 ? "Sem custo" : `${money(left)}/mês`}>
        {cost <= 0 ? "Cadastre o custo por cliente para saber a sobra."
          : left <= 0 ? "Cada cliente dá prejuízo: suba o preço ou corte custo."
          : gap > 0 ? `A implantação não cobre ${money(gap)}: paga-se no mês ${Math.ceil(gap / left)}.`
          : `A implantação já deixa ${money(-gap)} no 1º dia.`}
      </Signal>

      <Signal icon={Scale} title="Contra o mercado" level={!avg ? "none" : price > top ? "bad" : price > avg || price < avg / 2 ? "warn" : "good"}
        value={!avg ? "—" : diff === 0 ? "Na média" : `${Math.abs(diff)}% ${diff < 0 ? "abaixo" : "acima"}`}>
        {!avg ? <Link href="/gestao/concorrentes" className="font-semibold text-primary">Cadastrar concorrentes</Link>
          : price < avg / 2 ? `Média ${money(avg)}: talvez você esteja deixando dinheiro na mesa.`
          : `Média de ${rivals.length} concorrente${rivals.length === 1 ? "" : "s"}: ${money(avg)}/mês.`}
      </Signal>

      <Signal icon={BadgeCheck} title="Promessa honesta" level={broken.length ? "bad" : soon ? "warn" : "good"}
        value={broken.length ? `${broken.length} em risco` : soon ? `${soon} em breve` : "Tudo pronto"}>
        <button type="button" onClick={onOffer} className="cursor-pointer text-left">
          {broken.length ? `Módulo inativo ou removido: ${broken.join(", ")}.`
            : soon ? "Itens que o site mostra e você ainda não entrega."
            : "Tudo o que o plano promete já está disponível."}{" "}
          <span className="font-semibold text-primary">Ver na matriz</span>
        </button>
      </Signal>
    </div>
  );
}

function Signal({ icon: Icon, title, level, value, children }: { icon: LucideIcon; title: string; level: Level; value: string; children: ReactNode }) {
  const color = LEVEL_COLOR[level];
  return (
    <Card className="relative space-y-1 overflow-hidden">
      <span aria-hidden className="absolute inset-x-0 top-0 h-1" style={{ backgroundColor: color }} />
      <div className="flex items-center gap-2 text-xs font-bold uppercase tracking-wider text-muted-foreground">
        <Icon className="size-4" style={{ color }} /> {title}
      </div>
      <div className="text-2xl font-black tabular-nums" style={{ color }}>{value}</div>
      <div className="text-xs text-muted-foreground">{children}</div>
    </Card>
  );
}
