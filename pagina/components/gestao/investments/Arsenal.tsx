"use client";

// Arsenal: o que o dinheiro comprou, com o peso de cada item no capital.
import { motion } from "motion/react";
import { ArrowDownRight, ExternalLink, Laptop, Package, Pencil, Plus, Trash2 } from "lucide-react";
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { toNumber } from "@/lib/gestao/business";
import { INFRA_KEY } from "@/lib/gestao/queries";
import { money } from "@/lib/gestao/tenants";
import { Btn, Card, Empty, Pill } from "@/components/imobgrowth/app/ui";
import { Chips } from "../parts";
import { SAAS } from "../costs/model";
import { EditModal } from "./EditModal";
import { KINDS, ageLabel, dayOf, kindOf, openLink, qty, shareOf, type Investment, type Kind } from "./model";

const ICONS = { investimento: Laptop, compra: Package, baixa: ArrowDownRight };
const FILTERS = { all: "Tudo", investimento: KINDS.investimento.label, compra: KINDS.compra.label, baixa: KINDS.baixa.label };

export function Arsenal({ list, total, onNew }: { list: Investment[]; total: number; onNew: () => void }) {
  const [filter, setFilter] = useState("all");
  const { busy, run } = useAction();
  const [editing, setEditing] = useState<Investment | null>(null);
  const shown = filter === "all" ? list : list.filter((i) => kindOf(i) === (filter as Kind));

  return (
    <Card className="space-y-4 p-5">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div>
          <h2 className="text-lg font-black">Arsenal</h2>
          <p className="text-xs text-muted-foreground">{list.length} {list.length === 1 ? "lançamento" : "lançamentos"}</p>
        </div>
        {list.length > 0 && <Chips options={FILTERS} value={filter} onChange={setFilter} />}
      </div>

      {list.length === 0 ? (
        <div className="space-y-3 text-center">
          <Empty>O arsenal está vazio. Lance o primeiro equipamento ou material que você comprou para a operação.</Empty>
          <Btn onClick={onNew}><Plus className="size-4" /> Nova compra</Btn>
        </div>
      ) : shown.length === 0 && <Empty>Nenhum lançamento deste tipo.</Empty>}

      <ul className="space-y-2">
        {shown.map((inv, n) => {
          const kind = kindOf(inv);
          const { color, label } = KINDS[kind];
          const Icon = ICONS[kind];
          const value = shareOf(inv);
          const others = (inv.platforms ?? []).filter((p) => p !== INFRA_KEY).map((p) => SAAS[p] ?? p);
          const shared = (inv.platforms?.length ?? 0) > 1;
          const out = kind === "baixa";
          const weight = !out && total > 0 ? Math.round((value / total) * 100) : 0;
          const day = dayOf(inv);
          const id = String(inv._id ?? inv.id ?? "");
          return (
            <motion.li key={id} initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }} transition={{ delay: Math.min(n * 0.04, 0.4) }}
              className="space-y-2 rounded-xl border border-border p-3 transition hover:border-primary/50" style={{ borderLeft: `3px solid ${color}` }}>
              <div className="flex items-start gap-3">
                <span className="flex size-10 shrink-0 items-center justify-center rounded-xl" style={{ color, backgroundColor: `${color}22` }}>
                  <Icon className="size-5" />
                </span>
                <div className="min-w-0 flex-1 space-y-1">
                  <div className="text-sm font-bold">{inv.nome || "-"}</div>
                  <div className="flex flex-wrap items-center gap-2 text-xs text-muted-foreground">
                    <Pill color={color}>{label}</Pill>
                    {!out && value <= 0 && <Pill color="#EF4444">sem valor</Pill>}
                    <span>
                      {[
                        day && `${day.split("-").reverse().join("/")} (${ageLabel(day)})`,
                        `${qty(inv.quantidade)} un (${money(toNumber(inv.custoUnitario))}/un)`,
                        inv.fornecedor,
                        inv.itemNome && `Estoque: ${inv.itemNome}`,
                        inv.observacoes,
                      ].filter(Boolean).join(" · ")}
                    </span>
                  </div>
                </div>
                <div className="shrink-0 text-right">
                  <div className="text-lg font-black tabular-nums">{out ? "-" : ""}{money(value)}</div>
                  {shared && <div className="text-xs text-muted-foreground">de {money(toNumber(inv.valorTotal))} · com {others.join(", ")}</div>}
                  {weight > 0 && <div className="text-xs text-muted-foreground">{weight}% do capital</div>}
                </div>
              </div>
              <div className="flex items-center gap-3">
                <div className="h-1 flex-1 overflow-hidden rounded-full bg-muted">
                  <div className="h-full" style={{ width: `${weight}%`, backgroundColor: color }} />
                </div>
                {inv.linkProduto && (
                  <button type="button" className="flex cursor-pointer items-center gap-1 text-xs font-semibold text-primary" onClick={() => openLink(inv.linkProduto!)}>
                    <ExternalLink className="size-3.5" /> Abrir link
                  </button>
                )}
                {!out && (
                  <button type="button" className="flex cursor-pointer items-center gap-1 text-xs font-semibold text-muted-foreground hover:text-primary"
                    onClick={() => setEditing(inv)}>
                    <Pencil className="size-3.5" /> Editar
                  </button>
                )}
                <button type="button" disabled={busy}
                  className="flex cursor-pointer items-center gap-1 text-xs font-semibold text-muted-foreground hover:text-red-500 disabled:opacity-50"
                  onClick={() => window.confirm(`Excluir lançamento?\n\nRemover "${inv.nome}"?${shared ? " Ele sai de todas as infras que o dividem." : ""} Se for uma compra ou baixa vinculada a insumo, o saldo do estoque será revertido.`)
                    && void run(() => mutate("platform_inventory:deleteInvestment", { investmentId: id, revertStock: true }), "Lançamento excluído.")}>
                  <Trash2 className="size-3.5" /> Excluir
                </button>
              </div>
            </motion.li>
          );
        })}
      </ul>
      {editing && <EditModal inv={editing} onClose={() => setEditing(null)} />}
    </Card>
  );
}
