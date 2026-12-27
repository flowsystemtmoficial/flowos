"use client";

// Raio-X da queima: para onde vai o dinheiro, do maior para o menor.
import { motion } from "motion/react";
import { Plus } from "lucide-react";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { toNumber } from "@/lib/gestao/business";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Btn, Card, Empty, Pill } from "@/components/imobgrowth/app/ui";
import { SAAS, byCategory, categoryColor, idOf, monthlyOf, platformsOf, shareOf, type Cost } from "./model";
import { P } from "@/lib/gestao/product";

const percent = (value: number, total: number) => (total > 0 ? Math.round((value / total) * 100) : 0);

export function Ledger({ costs, monthly, onEdit, onNew }: { costs: Cost[]; monthly: number; onEdit: (c: Cost) => void; onNew: () => void }) {
  const { busy, run } = useAction();
  const categories = byCategory(costs);
  // Ativos primeiro, pelo peso no mês; únicos e inativos ficam no fim.
  const sorted = [...costs].sort((a, b) => Number(a.ativo === false) - Number(b.ativo === false) || monthlyOf(b) - monthlyOf(a) || shareOf(b) - shareOf(a));

  return (
    <Card className="space-y-4 p-5">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div>
          <h2 className="text-lg font-black">Raio-X da queima</h2>
          <p className="text-xs text-muted-foreground">{costs.length} {costs.length === 1 ? "custo cadastrado" : "custos cadastrados"}</p>
        </div>
        <Btn onClick={onNew}><Plus className="size-4" /> Novo custo</Btn>
      </div>

      {categories.length > 0 && (
        <div className="space-y-2">
          <div className="flex h-4 gap-0.5 overflow-hidden rounded-full bg-muted">
            {categories.map((c) => (
              <motion.div key={c.category} title={`${c.category}: ${money(c.value)}`} style={{ backgroundColor: categoryColor(c.category) }}
                initial={{ width: 0 }} animate={{ width: `${percent(c.value, monthly)}%` }} transition={{ duration: 0.6 }} />
            ))}
          </div>
          <div className="flex flex-wrap gap-x-4 gap-y-1 text-xs">
            {categories.map((c) => (
              <span key={c.category} className="flex items-center gap-1.5">
                <span className="size-2 rounded-full" style={{ backgroundColor: categoryColor(c.category) }} />
                {c.category} <b className="tabular-nums">{percent(c.value, monthly)}%</b>
              </span>
            ))}
          </div>
        </div>
      )}

      {costs.length === 0 && <Empty>Nenhum custo cadastrado para {P.name} ainda.</Empty>}

      <ul className="space-y-2">
        {sorted.map((c) => {
          const plats = platformsOf(c);
          const domain = (c.domain_name ?? c.domainName ?? "").trim();
          const weight = percent(monthlyOf(c), monthly);
          const color = categoryColor(c.categoria || "Outros");
          const rec = c.recorrencia ?? "mensal";
          return (
            <li key={idOf(c)} className={cn("rounded-xl border border-border p-3 transition hover:border-primary/50", c.ativo === false && "opacity-50")}
              style={{ borderLeft: `3px solid ${color}` }}>
              <div className="flex flex-wrap items-center gap-3">
                <div className="min-w-0 flex-1 space-y-1">
                  <div className="flex flex-wrap items-center gap-2 font-bold">
                    {c.nome || "-"} {domain && <Pill color="#38BDF8">{domain}</Pill>} {c.ativo === false && <Pill>inativo</Pill>}
                  </div>
                  <div className="text-xs text-muted-foreground">
                    {c.categoria || "Geral"} · {rec === "unico" ? "único" : rec}
                    {plats.length > 1 && ` · sua parte de ${money(toNumber(c.valor))}`}
                    {c.observacoes && ` · ${c.observacoes}`}
                  </div>
                  {plats.length > 1 && (
                    <div className="flex flex-wrap gap-1">
                      {plats.map((p) => <Pill key={p}>{SAAS[p] ?? p}</Pill>)}
                    </div>
                  )}
                </div>
                <div className="text-right">
                  <div className="text-lg font-black tabular-nums">{money(shareOf(c))}</div>
                  <div className="text-xs text-muted-foreground">
                    {weight > 0 ? `${weight}% do mês` : c.ativo === false ? "fora da conta" : rec === "unico" ? "uma vez" : "menos de 1%"}
                  </div>
                </div>
                <div className="flex gap-2">
                  <Btn variant="ghost" onClick={() => onEdit(c)}>Editar</Btn>
                  <Btn variant="danger" disabled={busy}
                    onClick={() => window.confirm(`Excluir custo?\n\nRemover "${c.nome}"?`) && void run(() => mutate("platform_costs:delete", { costId: idOf(c) }), "Custo excluído.")}>
                    Excluir
                  </Btn>
                </div>
              </div>
              {weight > 0 && (
                <div className="mt-2 h-1 overflow-hidden rounded-full bg-muted">
                  <div className="h-full" style={{ width: `${weight}%`, backgroundColor: color }} />
                </div>
              )}
            </li>
          );
        })}
      </ul>
    </Card>
  );
}
