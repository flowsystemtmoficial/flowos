"use client";

// Sala de Margem: edita os custos por cliente de um nicho vendo a margem reagir.
import { Eye, EyeOff, Plus, Undo2, X } from "lucide-react";
import { MotionConfig, motion } from "motion/react";
import { useState, type KeyboardEvent } from "react";
import { useAction } from "@/lib/imob-app/queries";
import { NICHE_CATEGORIES, saveNiche, toField, toNumber, type Market, type Niche } from "@/lib/gestao/business";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Btn, Select, inputClass } from "@/components/imobgrowth/app/ui";
import { Dialog, DialogContent, DialogTitle } from "@/components/ui/dialog";
import { CostRoomPanel, signed, verdict, type Line } from "./CostRoomPanel";
import { totals } from "./model";
import { useCosts, useUnit } from "./useUnit";

type Draft = { id: string; name: string; category: string; amount: string; recurrence: "mensal" | "unico"; off?: boolean };

const COLORS: Record<string, string> = {
  Equipe: "#38BDF8", "Aluguel / estrutura": "#A78BFA", Equipamentos: "#2DD4BF", Marketing: "#FBBF24", Outros: "#F472B6",
};
const colorOf = (category: string) => COLORS[category] ?? "#94A3B8";

/** Atalhos; `key` esconde o atalho quando já existe um item parecido. */
const PRESETS = [
  { label: "IA", key: "ia /", name: "IA / LLM (tokens)", category: "Outros", recurrence: "mensal" },
  { label: "WhatsApp", key: "whatsapp", name: "API oficial do WhatsApp", category: "Outros", recurrence: "mensal" },
  { label: "Hospedagem", key: "hosped", name: "Hospedagem", category: "Aluguel / estrutura", recurrence: "mensal" },
  { label: "Suporte", key: "suporte", name: "Suporte", category: "Equipe", recurrence: "mensal" },
  { label: "Implantação", key: "implanta", name: "Implantação", category: "Equipe", recurrence: "unico" },
  { label: "Aquisição", key: "aquisi", name: "Aquisição do cliente", category: "Marketing", recurrence: "unico" },
] as const;

/** O que vai para o banco: sem linhas vazias e sem o "testar sem", que é só simulação. */
const toCosts = (items: Draft[]) =>
  items
    .filter((c) => c.name.trim() || toNumber(c.amount))
    .map((c) => ({ id: c.id, name: c.name.trim(), category: c.category || "Outros", amount: toNumber(c.amount), recurrence: c.recurrence }));

const sumOf = (items: { amount: number | string; recurrence: string }[], recurrence: Draft["recurrence"]) =>
  items.filter((c) => c.recurrence === recurrence).reduce((s, c) => s + toNumber(c.amount), 0);

export function CostsModal({ market, niche, onClose }: { market: Market; niche: Niche; onClose: () => void }) {
  const [initial] = useState<Draft[]>(() =>
    (niche.costs ?? []).map((c, i) => ({
      id: c.id ?? String(i), name: c.name ?? "", category: c.category || "Outros", amount: toField(c.amount),
      recurrence: c.recurrence === "unico" ? "unico" : "mensal",
    })));
  const [items, setItems] = useState(initial);
  const [removed, setRemoved] = useState<{ item: Draft; index: number } | null>(null);
  const [focusId, setFocusId] = useState("");
  const [confirming, setConfirming] = useState(false);
  const [simulated, setSimulated] = useState<number | null>(null);
  const { busy, run } = useAction();
  const { unit, plans, planId, setPlanId } = useUnit();
  const costs = useCosts();

  const published = unit?.price ?? 0;
  const price = simulated ?? published;
  const active = items.filter((c) => !c.off);
  const monthly = sumOf(active, "mensal");
  const state = verdict(price, monthly);
  const hidden = items.length - active.length;
  const dirty = JSON.stringify(toCosts(items)) !== JSON.stringify(toCosts(initial));
  // O rodapé compara o que está salvo com o que vai ser salvo, então ignora os itens ocultos pela simulação.
  const before = price - sumOf(toCosts(initial), "mensal");
  const after = price - sumOf(toCosts(items), "mensal");

  const patch = (id: string, change: Partial<Draft>) => setItems((list) => list.map((c) => (c.id === id ? { ...c, ...change } : c)));
  const add = (draft: Pick<Draft, "name" | "category" | "recurrence">) => {
    const id = crypto.randomUUID();
    setItems((list) => [...list, { id, amount: "", ...draft }]);
    setFocusId(id);
  };
  const remove = (id: string) => {
    const index = items.findIndex((c) => c.id === id);
    setRemoved({ item: items[index], index });
    setItems(items.filter((c) => c.id !== id));
  };
  const undo = () => {
    if (!removed) return;
    setItems((list) => [...list.slice(0, removed.index), removed.item, ...list.slice(removed.index)]);
    setRemoved(null);
  };

  const save = async () => {
    if (busy) return;
    if (await run(async () => (await saveNiche(market, niche, { costs: toCosts(items) }), true), "Custos salvos.")) onClose();
  };
  const close = () => (dirty ? setConfirming(true) : onClose());
  const onKeyDown = (e: KeyboardEvent) => {
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "s") {
      e.preventDefault();
      void save();
    }
  };

  const lines: Line[] = active.map((c) => ({
    id: c.id, label: c.name.trim() || c.category, color: colorOf(c.category), value: toNumber(c.amount), once: c.recurrence === "unico",
  }));

  const lane = (recurrence: Draft["recurrence"], title: string) => {
    const list = items.filter((c) => c.recurrence === recurrence);
    const total = sumOf(active, recurrence);
    const presets = PRESETS.filter((p) => p.recurrence === recurrence && !items.some((c) => c.name.toLowerCase().includes(p.key)));
    return (
      <section className="space-y-2">
        <div className="flex items-baseline justify-between gap-2">
          <h3 className="text-xs font-bold uppercase tracking-wider text-muted-foreground">{title}</h3>
          <b className="text-lg font-black tabular-nums">{money(total)}{recurrence === "mensal" && <span className="text-xs text-muted-foreground">/mês</span>}</b>
        </div>

        {list.map((c) => {
          const value = toNumber(c.amount);
          const base = recurrence === "mensal" ? price : total;
          const share = base > 0 && !c.off ? (value / base) * 100 : 0;
          return (
            <motion.div key={c.id} initial={{ opacity: 0, x: -12 }} animate={{ opacity: c.off ? 0.45 : 1, x: 0 }}
              className="relative space-y-2 overflow-hidden rounded-xl border border-border bg-card p-3 pl-4 focus-within:border-primary/60">
              <span aria-hidden className="absolute inset-y-0 left-0 w-1" style={{ backgroundColor: colorOf(c.category) }} />
              <div className="flex items-center gap-1">
                <input autoFocus={c.id === focusId} aria-label="Nome do custo" placeholder="O que é este custo?" value={c.name}
                  onChange={(e) => patch(c.id, { name: e.target.value })}
                  className={cn("min-w-0 flex-1 bg-transparent text-sm font-semibold outline-none placeholder:text-muted-foreground", c.off && "line-through")} />
                <button type="button" onClick={() => patch(c.id, { off: !c.off })} aria-pressed={!!c.off}
                  title={c.off ? "Voltar a contar" : "Testar sem este custo"} aria-label={c.off ? "Voltar a contar" : "Testar sem este custo"}
                  className="cursor-pointer rounded-md p-1.5 text-muted-foreground hover:bg-muted hover:text-foreground">
                  {c.off ? <EyeOff className="size-4" /> : <Eye className="size-4" />}
                </button>
                <button type="button" onClick={() => remove(c.id)} title="Remover" aria-label={`Remover ${c.name || "custo"}`}
                  className="cursor-pointer rounded-md p-1.5 text-muted-foreground hover:bg-red-500/10 hover:text-red-500">
                  <X className="size-4" />
                </button>
              </div>

              <div className="flex flex-wrap items-center gap-2">
                <Select aria-label="Categoria" className="w-auto py-1.5 text-xs"
                  options={Object.fromEntries([...new Set([...NICHE_CATEGORIES, c.category])].map((v) => [v, v]))}
                  value={c.category} onChange={(e) => patch(c.id, { category: e.target.value })} />
                <div className="flex overflow-hidden rounded-lg border border-border text-xs">
                  {(["mensal", "unico"] as const).map((r) => (
                    <button key={r} type="button" aria-pressed={c.recurrence === r} onClick={() => patch(c.id, { recurrence: r })}
                      className={cn("cursor-pointer px-2.5 py-1.5", c.recurrence === r ? "bg-primary/20 font-bold text-foreground" : "text-muted-foreground hover:bg-muted")}>
                      {r === "mensal" ? "Mensal" : "Único"}
                    </button>
                  ))}
                </div>
                <div className="relative ml-auto w-32">
                  <span aria-hidden className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-xs text-muted-foreground">R$</span>
                  <input aria-label="Valor" inputMode="decimal" placeholder="0" value={c.amount}
                    onChange={(e) => patch(c.id, { amount: e.target.value })}
                    onKeyDown={(e) => e.key === "Enter" && add({ name: "", category: "Outros", recurrence })}
                    className={cn(inputClass, "py-1.5 pl-9 text-right font-black tabular-nums")} />
                </div>
              </div>

              <div className="flex items-center gap-2">
                <div className="h-1.5 flex-1 overflow-hidden rounded-full bg-muted">
                  <motion.div className="h-full rounded-full" style={{ backgroundColor: colorOf(c.category) }}
                    initial={{ width: 0 }} animate={{ width: `${Math.min(100, share)}%` }} />
                </div>
                <span className="w-32 shrink-0 text-right text-[11px] tabular-nums text-muted-foreground">
                  {c.off ? "fora da simulação" : base > 0 ? `${share.toFixed(0)}% ${recurrence === "mensal" ? "da mensalidade" : "da ativação"}` : ""}
                </span>
              </div>
            </motion.div>
          );
        })}

        <div className="flex flex-wrap gap-2">
          {presets.map((p) => (
            <button key={p.key} type="button" onClick={() => add({ name: p.name, category: p.category, recurrence })}
              className="flex cursor-pointer items-center gap-1 rounded-full border border-dashed border-border px-3 py-1 text-xs text-muted-foreground hover:border-primary hover:text-foreground">
              <Plus className="size-3" /> {p.label}
            </button>
          ))}
          <button type="button" onClick={() => add({ name: "", category: "Outros", recurrence })}
            className="flex cursor-pointer items-center gap-1 rounded-full border border-primary/50 px-3 py-1 text-xs font-bold text-primary hover:bg-primary/10">
            <Plus className="size-3" /> Outro
          </button>
        </div>
      </section>
    );
  };

  return (
    <Dialog open onOpenChange={(v) => !v && close()}>
      <DialogContent aria-describedby={undefined} onKeyDown={onKeyDown}
        className="flex max-h-[92vh] w-[calc(100%-1rem)] max-w-6xl flex-col gap-0 overflow-hidden p-0">
        <MotionConfig reducedMotion="user">
          <header className="border-b border-border py-4 pl-5 pr-12">
            <div className="flex flex-wrap items-center justify-between gap-3">
              <div className="min-w-0">
                <div className="text-[11px] font-black uppercase tracking-[0.25em] text-primary">Sala de Margem</div>
                <DialogTitle className="truncate text-xl font-black">{niche.name}</DialogTitle>
              </div>
              <div className="flex flex-wrap items-center gap-2">
                {Object.keys(plans).length > 1 && (
                  <Select aria-label="Plano" className="w-auto py-1.5" options={plans} value={planId}
                    onChange={(e) => { setPlanId(e.target.value); setSimulated(null); }} />
                )}
                <span className="flex items-center gap-2 rounded-full border px-3 py-1.5 text-xs font-black uppercase tracking-wider"
                  style={{ color: state.color, borderColor: `${state.color}66`, backgroundColor: `${state.color}14` }}>
                  <span className="size-2 animate-pulse rounded-full" style={{ backgroundColor: state.color }} />
                  {state.label}
                  {price > 0 && <span className="tabular-nums lg:hidden">{signed(price - monthly)}</span>}
                </span>
              </div>
            </div>
          </header>

          <div className="min-h-0 flex-1 overflow-y-auto lg:grid lg:grid-cols-[1fr_23rem] lg:grid-rows-[minmax(0,1fr)] lg:overflow-hidden">
            <div className="space-y-6 p-5 lg:overflow-y-auto">
              {lane("mensal", "Todo mês")}
              {lane("unico", "Para ativar (uma vez)")}
            </div>
            <aside className="border-t border-border bg-muted/20 p-5 lg:overflow-y-auto lg:border-l lg:border-t-0">
              <CostRoomPanel lines={lines} price={price} published={published} onPrice={setSimulated}
                setup={unit?.setup ?? 0} planName={unit?.planName ?? "preço simulado"}
                fixed={costs.data ? totals(costs.data).monthly : null} />
            </aside>
          </div>

          <footer className="space-y-2 border-t border-border px-5 py-3">
            {removed && (
              <div className="flex items-center justify-between gap-2 rounded-lg bg-muted px-3 py-1.5 text-xs">
                <span className="truncate">“{removed.item.name || removed.item.category}” removido.</span>
                <button type="button" onClick={undo} className="flex shrink-0 cursor-pointer items-center gap-1 font-bold text-primary">
                  <Undo2 className="size-3.5" /> Desfazer
                </button>
              </div>
            )}
            <div className="flex flex-wrap items-center justify-between gap-3">
              <div className="text-sm">
                {confirming ? (
                  <b>Há alterações não salvas.</b>
                ) : price > 0 ? (
                  <>
                    <span className="text-muted-foreground">Sobra: </span>
                    <b className="tabular-nums">{signed(before)}</b>
                    {after !== before && (
                      <>
                        <span className="text-muted-foreground"> → </span>
                        <b className="tabular-nums">{signed(after)}</b>
                        <b className={cn("ml-1 tabular-nums", after > before ? "text-emerald-500" : "text-red-500")}>
                          ({after > before ? "+" : "− "}{money(Math.abs(after - before))})
                        </b>
                      </>
                    )}
                  </>
                ) : null}
                {!confirming && hidden > 0 && <span className="block text-xs text-muted-foreground">Itens ocultos continuam salvos.</span>}
              </div>
              <div className="ml-auto flex flex-wrap gap-2">
                {confirming ? (
                  <>
                    <Btn variant="ghost" onClick={() => setConfirming(false)}>Continuar editando</Btn>
                    <Btn variant="danger" onClick={onClose}>Sair sem salvar</Btn>
                  </>
                ) : (
                  <Btn variant="ghost" disabled={!dirty} onClick={() => { setItems(initial); setRemoved(null); }}>Descartar</Btn>
                )}
                <Btn loading={busy} title="Ctrl+S" onClick={() => void save()}>Salvar</Btn>
              </div>
            </div>
          </footer>
        </MotionConfig>
      </DialogContent>
    </Dialog>
  );
}
