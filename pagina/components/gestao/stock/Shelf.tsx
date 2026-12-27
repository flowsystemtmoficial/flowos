"use client";

// Prateleira de insumos (saldo × mínimo) e a tela de primeiro uso.
import { motion } from "motion/react";
import { ExternalLink, Minus, Pencil, Plus, Trash2 } from "lucide-react";
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { toNumber } from "@/lib/gestao/business";
import { money } from "@/lib/gestao/tenants";
import { Btn, Card, Empty, Pill } from "@/components/imobgrowth/app/ui";
import { openLink, qty, type Item } from "../investments/model";
import { Chips } from "../parts";
import { STATUS, idOf, statusOf, unitOf } from "./model";

const FILTERS = { all: "Todos", alert: "Repor", kit: "Do kit" };
const action = "flex cursor-pointer items-center gap-1 text-xs font-semibold text-muted-foreground hover:text-foreground disabled:opacity-50";
const inKit = (i: Item) => i.essencial !== false && toNumber(i.kitPorProduto) > 0;

export function Shelf({ items, onRestock, onConsume, onEdit }: {
  items: Item[]; onRestock: (i: Item) => void; onConsume: (i: Item) => void; onEdit: (i: Item) => void;
}) {
  const [filter, setFilter] = useState("all");
  const { busy, run } = useAction();
  const shown = items.filter((i) => (filter === "alert" ? statusOf(i) !== "ok" : filter === "kit" ? inKit(i) : true));

  return (
    <section className="space-y-3">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h2 className="text-lg font-black">Prateleira <span className="text-sm font-semibold text-muted-foreground">({items.length})</span></h2>
        <Chips options={FILTERS} value={filter} onChange={setFilter} />
      </div>
      {shown.length === 0 && <Empty>Nenhum insumo neste filtro.</Empty>}
      <ul className="grid gap-3 sm:grid-cols-2 xl:grid-cols-3">
        {shown.map((item, n) => {
          const stock = toNumber(item.quantidadeAtual);
          const min = toNumber(item.estoqueMinimo);
          const { color, label } = STATUS[statusOf(item)];
          // A barra enche em 3x o mínimo; o traço marca o mínimo.
          const scale = Math.max(stock, min * 3, 1);
          const un = unitOf(item);
          return (
            <motion.li key={idOf(item)} initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }} transition={{ delay: Math.min(n * 0.04, 0.4) }}>
              <Card className="flex h-full flex-col gap-3 transition hover:border-primary/50">
                <div className="flex items-start justify-between gap-2">
                  <div className="min-w-0">
                    <div className="truncate text-sm font-bold">{item.nome || "-"}</div>
                    <div className="truncate text-xs text-muted-foreground">
                      {[`${money(toNumber(item.custoUnitario))}/${un}`, inKit(item) && `${qty(item.kitPorProduto)}/kit`, item.fornecedor].filter(Boolean).join(" · ")}
                    </div>
                  </div>
                  <Pill color={color}>{label}</Pill>
                </div>
                <div className="flex items-baseline gap-1">
                  <span className="text-4xl font-black tabular-nums" style={{ color }}>{qty(stock)}</span>
                  <span className="text-sm text-muted-foreground">{un} · mínimo {qty(min)}</span>
                </div>
                <div className="relative h-2 rounded-full bg-muted">
                  <motion.div className="h-full rounded-full" style={{ backgroundColor: color }}
                    initial={{ width: 0 }} animate={{ width: `${(stock / scale) * 100}%` }} transition={{ duration: 0.6 }} />
                  {min > 0 && <span aria-hidden className="absolute -top-0.5 h-3 w-0.5 bg-foreground/60" style={{ left: `${(min / scale) * 100}%` }} />}
                </div>
                <div className="mt-auto flex flex-wrap items-center gap-x-3 gap-y-2 pt-1">
                  <Btn className="px-2.5 py-1 text-xs" onClick={() => onRestock(item)}><Plus className="size-3.5" /> Repor</Btn>
                  <button type="button" className={action} disabled={stock <= 0} onClick={() => onConsume(item)}><Minus className="size-3.5" /> Baixa</button>
                  <button type="button" className={action} onClick={() => onEdit(item)}><Pencil className="size-3.5" /> Editar</button>
                  {item.linkRecompra && (
                    <button type="button" className={action} onClick={() => openLink(item.linkRecompra!)}><ExternalLink className="size-3.5" /> Loja</button>
                  )}
                  <button type="button" aria-label={`Excluir ${item.nome}`} className={`${action} ml-auto hover:!text-red-500`} disabled={busy}
                    onClick={() => window.confirm(`Excluir insumo?\n\nRemover "${item.nome}" do controle de estoque?`)
                      && void run(() => mutate("platform_inventory:deleteItem", { itemId: idOf(item) }), "Insumo excluído.")}>
                    <Trash2 className="size-3.5" />
                  </button>
                </div>
              </Card>
            </motion.li>
          );
        })}
      </ul>
    </section>
  );
}

const STEPS = [
  ["Cadastre as peças", "Cada material que você compra para entregar a um cliente."],
  ["Diga o que vai no kit", "Quantas unidades de cada peça formam um kit completo."],
  ["Monte e entregue", "A tela mostra o gargalo, calcula a compra e dá baixa sozinha."],
];
const IDEAS = ["Placa QR", "Cartão de visita", "Adesivo", "Panfleto"];

export function FirstKit({ onNew }: { onNew: (name?: string) => void }) {
  return (
    <Card className="relative overflow-hidden border-primary/40 bg-gradient-to-br from-primary/20 via-card to-card p-5 md:p-8">
      <div aria-hidden className="pointer-events-none absolute -right-24 -top-24 size-80 rounded-full bg-primary/20 blur-3xl" />
      <div className="relative space-y-6">
        <div>
          <span className="text-xs font-bold uppercase tracking-[0.2em] text-primary">Linha parada</span>
          <h2 className="mt-1 text-3xl font-black tracking-tight md:text-4xl">Monte o seu primeiro kit</h2>
        </div>
        <ol className="grid gap-3 md:grid-cols-3">
          {STEPS.map(([title, text], n) => (
            <motion.li key={title} initial={{ opacity: 0, y: 12 }} animate={{ opacity: 1, y: 0 }} transition={{ delay: n * 0.1 }}
              className="rounded-xl border border-border bg-background/50 p-4">
              <span className="text-3xl font-black text-primary">{n + 1}</span>
              <b className="mt-1 block text-sm">{title}</b>
              <span className="text-xs text-muted-foreground">{text}</span>
            </motion.li>
          ))}
        </ol>
        <div className="space-y-2">
          <p className="text-xs text-muted-foreground">Comece por uma sugestão (nada é gravado sem você salvar):</p>
          <div className="flex flex-wrap gap-2">
            {IDEAS.map((name) => (
              <Btn key={name} variant="ghost" onClick={() => onNew(name)}><Plus className="size-4" /> {name}</Btn>
            ))}
            <Btn onClick={() => onNew()}>Outra peça</Btn>
          </div>
        </div>
      </div>
    </Card>
  );
}
