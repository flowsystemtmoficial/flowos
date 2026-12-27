"use client";

// Aba Vale a pena: o argumento de venda e os números que o sustentam.
import { Copy } from "lucide-react";
import { motion } from "motion/react";
import { toast } from "sonner";
import type { Market, Niche } from "@/lib/gestao/business";
import type { Plan } from "@/lib/gestao/plans";
import { money } from "@/lib/gestao/tenants";
import { Btn, Card, copy } from "@/components/imobgrowth/app/ui";
import { account, NicheAccount, NicheCosts } from "../NicheEconomics";
import { Kpi } from "../parts";
import { LEVEL_COLOR, payback, roi, verdict } from "./model";

export function ClientCase({ plan, gain, estimated, market, niche }: {
  plan: Plan | undefined; gain: number; estimated: boolean; market: Market | null | undefined; niche: Niche | undefined;
}) {
  return (
    <div className="space-y-4">
      {plan && gain > 0 ? <Balance plan={plan} gain={gain} estimated={estimated} niche={niche} /> : (
        <Card className="text-sm text-muted-foreground">
          {!plan ? "Crie um plano na aba Oferta." : "Ainda não há a conta do nicho (quanto a infra gera para o cliente). Preencha abaixo."}
        </Card>
      )}
      {niche && market ? (
        <div className="grid items-start gap-3 lg:grid-cols-2">
          <NicheAccount market={market} niche={niche} />
          <NicheCosts market={market} niche={niche} />
        </div>
      ) : (
        <Card className="text-sm text-muted-foreground">Nenhum nicho ainda. Crie em Nichos para calcular a conta e os custos.</Card>
      )}
    </div>
  );
}

function Balance({ plan, gain, estimated, niche }: { plan: Plan; gain: number; estimated: boolean; niche: Niche | undefined }) {
  const pay = plan.monthlyPrice;
  const setup = plan.setupPrice;
  const value = roi(gain, setup, pay);
  const months = payback(setup, gain, pay);
  const color = LEVEL_COLOR[verdict(value).level];
  const max = Math.max(gain, pay, 1);
  const { sales } = account(niche);
  const basis = estimated || sales <= 0 ? "1 venda a mais por mês"
    : `cerca de ${sales.toLocaleString("pt-BR", { maximumFractionDigits: 2 })} venda a mais por mês`;
  const pitch = [
    `Pelas nossas contas, com ${basis}, o ganho estimado é de ${money(gain)} por mês.`,
    `O ${plan.name} custa ${money(pay)}/mês${setup > 0 ? ` + ${money(setup)} de implantação` : ""}.`,
    ...(gain > pay ? [`Sobram cerca de ${money(gain - pay)} por mês para você.`] : []),
    "É uma estimativa, não uma promessa de venda: dá para refazer com os seus números.",
  ].join(" ");

  return (
    <Card className="space-y-4 p-5">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h3 className="text-lg font-black">A balança do cliente</h3>
        <Btn variant="ghost" onClick={() => void copy(pitch, () => toast.success("Argumento copiado."))}>
          <Copy className="size-4" /> Copiar argumento
        </Btn>
      </div>

      <div className="grid gap-4 lg:grid-cols-[1fr_18rem]">
        <div className="space-y-3">
          {([["Ele ganha", gain, "#10B981"], ["Ele paga", pay, "var(--primary)"]] as const).map(([label, v, c]) => (
            <div key={label} className="space-y-1">
              <div className="flex items-baseline justify-between">
                <span className="text-sm text-muted-foreground">{label} por mês</span>
                <b className="text-2xl font-black tabular-nums">{money(v)}</b>
              </div>
              <div className="h-5 overflow-hidden rounded-full bg-muted">
                <motion.div className="h-full rounded-full" style={{ backgroundColor: c }} initial={{ width: 0 }} animate={{ width: `${(v / max) * 100}%` }} />
              </div>
            </div>
          ))}
        </div>
        <blockquote className="rounded-xl bg-muted/50 p-3 text-sm italic">“{pitch}”</blockquote>
      </div>

      <div className="grid gap-3 sm:grid-cols-3">
        <Kpi label="Retorno no 1º ano" value={`${value.toFixed(1).replace(".", ",")}x`} hint="ganho ÷ o que paga" color={color} />
        <Kpi label="Implantação se paga em" value={months == null ? "—" : months === 0 ? "já no 1º mês" : `${months} ${months === 1 ? "mês" : "meses"}`} hint={setup > 0 ? "ganho − mensalidade" : "não há implantação"} />
        <Kpi label="Sobra para ele/mês" value={money(Math.max(0, gain - pay))} hint="ganho depois de pagar você" />
      </div>
      {estimated && <p className="text-xs text-muted-foreground">Estimativa do nicho: 1 venda a mais por mês pelo LTV médio. Preencha &quot;A conta&quot; para refinar.</p>}
    </Card>
  );
}
