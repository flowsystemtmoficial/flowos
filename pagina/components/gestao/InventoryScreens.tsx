"use client";

// Financeiro › Estoque: quantos kits dá para entregar, o que trava e o que comprar (lançamentos ficam em InvestmentsScreen).
import { Package, Plus } from "lucide-react";
import { MotionConfig } from "motion/react";
import { useState } from "react";
import { toNumber } from "@/lib/gestao/business";
import { Btn, Page, QueryState } from "@/components/imobgrowth/app/ui";
import { useInventory, type Item } from "./investments/model";
import { Command } from "./stock/Command";
import { Anatomy, Planner } from "./stock/Kit";
import { FirstKit, Shelf } from "./stock/Shelf";
import { ConsumeModal, ItemModal, KitModal, RestockModal } from "./stock/modals";
import { autonomy, kitsOf, nextMove, partsOf } from "./stock/model";
import { P } from "@/lib/gestao/product";

type Open =
  | { type: "edit"; item: Item }
  | { type: "restock"; item: Item; quantity?: number }
  | { type: "consume"; item: Item }
  | { type: "kit" };

export function StockScreen() {
  const q = useInventory();
  const [open, setOpen] = useState<Open | null>(null);
  const close = () => setOpen(null);

  const items = q.data?.items ?? [];
  const summary = q.data?.summary ?? {};
  const parts = partsOf(items);
  const kits = kitsOf(parts);
  const newItem = (nome?: string) => setOpen({ type: "edit", item: { nome } });
  const restock = (item: Item, quantity?: number) => setOpen({ type: "restock", item, quantity });

  return (
    <MotionConfig reducedMotion="user">
      <Page title={`${P.name} · Linha de Montagem`} subtitle="Quantos kits você consegue entregar, o que trava a linha e o que comprar agora."
        actions={q.data && (
          <>
            <Btn variant="ghost" onClick={() => newItem()}><Plus className="size-4" /> Novo insumo</Btn>
            <Btn disabled={kits < 1} onClick={() => setOpen({ type: "kit" })}><Package className="size-4" /> Montar kit</Btn>
          </>
        )}>
        <QueryState q={q} />
        {q.data && (items.length === 0 ? <FirstKit onNew={newItem} /> : (
          <>
            <Command parts={parts} kits={kits} kitCost={toNumber(summary.custoUnitarioKit)} stockValue={toNumber(summary.valorEmEstoque)}
              critical={summary.itensCriticos ?? 0} pace={autonomy(q.data.investments ?? [], kits)} move={nextMove(parts)}
              onRestock={restock} onNew={() => newItem()} />
            {parts.length > 0 && (
              <div className="grid items-start gap-4 lg:grid-cols-2">
                <Anatomy parts={parts} kits={kits} />
                <Planner parts={parts} />
              </div>
            )}
            <Shelf items={items} onRestock={restock} onConsume={(item) => setOpen({ type: "consume", item })}
              onEdit={(item) => setOpen({ type: "edit", item })} />
          </>
        ))}
        {open?.type === "edit" && <ItemModal item={open.item} onClose={close} />}
        {open?.type === "restock" && <RestockModal item={open.item} suggested={open.quantity} onClose={close} />}
        {open?.type === "consume" && <ConsumeModal item={open.item} onClose={close} />}
        {open?.type === "kit" && <KitModal parts={parts} kits={kits} onClose={close} />}
      </Page>
    </MotionConfig>
  );
}
